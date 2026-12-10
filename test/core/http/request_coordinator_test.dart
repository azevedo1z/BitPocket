import 'dart:async';
import 'dart:io';

import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_bitbucket_adapter.dart';
import '../../support/http_harness.dart';

void main() {
  late HttpHarness harness;
  late FakeBitbucketAdapter adapter;
  late RequestCoordinator coordinator;

  setUp(() {
    harness = HttpHarness();
    adapter = harness.adapter;
    coordinator = harness.coordinator;
  });

  group('coalescing', () {
    test('identical GETs in flight share one request', () async {
      final response = adapter.hold('GET', 'user');

      final first = coordinator.getJson('user');
      final second = coordinator.getJson('user');
      response.complete(FakeResponse.json({'uuid': '{u1}'}));

      expect(await first, {'uuid': '{u1}'});
      expect(await second, {'uuid': '{u1}'});
      expect(adapter.countOf('GET', 'user'), 1);
    });

    test('a caller that stops waiting leaves the shared request running for '
        'the others', () async {
      final response = adapter.hold('GET', 'user');

      final leaving = coordinator.getJson('user').timeout(Duration.zero);
      final staying = coordinator.getJson('user');
      await expectLater(leaving, throwsA(isA<TimeoutException>()));
      response.complete(FakeResponse.json({'uuid': '{u1}'}));

      expect(await staying, {'uuid': '{u1}'});
      expect(adapter.countOf('GET', 'user'), 1);
    });

    test(
      'query parameter order does not change the request identity',
      () async {
        final response = adapter.hold('GET', 'repositories/ws?a=1&b=2');

        final first = coordinator.getJson(
          'repositories/ws',
          query: {'a': '1', 'b': '2'},
        );
        final second = coordinator.getJson(
          'repositories/ws',
          query: {'b': '2', 'a': '1'},
        );
        response.complete(FakeResponse.json({'values': <Object>[]}));
        await Future.wait([first, second]);

        expect(adapter.requests, hasLength(1));
      },
    );

    test('a text GET and a JSON GET of the same URL are separate', () async {
      adapter.on('GET', 'diff', (_) => FakeResponse.text('diff --git'));

      await Future.wait([
        coordinator.getText('diff'),
        coordinator.getJson('diff').then<Object?>((v) => v, onError: (_) {}),
      ]);

      expect(adapter.countOf('GET', 'diff'), 2);
    });

    test(
      'a GET after the previous one completed goes to the network again',
      () async {
        adapter.onJson('GET', 'user', {'uuid': '{u1}'});

        await coordinator.getJson('user');
        await coordinator.getJson('user');

        expect(adapter.countOf('GET', 'user'), 2);
      },
    );

    test('POSTs are never coalesced', () async {
      adapter.onJson('POST', 'pullrequests/1/approve', {'approved': true});

      await Future.wait([
        coordinator.postJson('pullrequests/1/approve'),
        coordinator.postJson('pullrequests/1/approve'),
      ]);

      expect(adapter.countOf('POST', 'pullrequests/1/approve'), 2);
    });
  });

  group('concurrency', () {
    test(
      'at most 4 requests are in flight; the rest wait their turn',
      () async {
        final held = [
          for (var i = 0; i < 6; i++) adapter.hold('GET', 'repo/$i'),
        ];

        final results = [
          for (var i = 0; i < 6; i++) coordinator.getJson('repo/$i'),
        ];
        await pumpEventQueue();
        expect(adapter.requests, hasLength(4));

        for (final response in held) {
          response.complete(FakeResponse.json(<String, Object>{}));
        }
        await Future.wait(results);

        expect(adapter.requests, hasLength(6));
        expect(adapter.peakConcurrency, 4);
      },
    );
  });

  group('rate limit', () {
    Matcher rateLimitedUntil(DateTime retryAt) => isA<RateLimited>().having(
      (failure) => failure.retryAt,
      'retryAt',
      retryAt,
    );

    test('a 429 fails with RateLimited at now plus Retry-After', () async {
      adapter.on(
        'GET',
        'user',
        (_) => FakeResponse.empty(429, headers: {'retry-after': '120'}),
      );

      await expectLater(
        coordinator.getJson('user'),
        throwsA(
          rateLimitedUntil(harness.clock.now.add(const Duration(seconds: 120))),
        ),
      );
    });

    test('a 429 without Retry-After waits the 60 s default', () async {
      adapter.on('GET', 'user', (_) => FakeResponse.empty(429));

      await expectLater(
        coordinator.getJson('user'),
        throwsA(
          rateLimitedUntil(harness.clock.now.add(const Duration(seconds: 60))),
        ),
      );
    });

    test(
      'requests inside the window fail without touching the network',
      () async {
        adapter
          ..on('GET', 'user', (_) => FakeResponse.empty(429))
          ..onJson('GET', 'user/workspaces', {'values': <Object>[]});
        final retryAt = harness.clock.now.add(const Duration(seconds: 60));
        await coordinator.getJson('user').catchError((_) => <String, Object>{});

        harness.clock.advance(const Duration(seconds: 59));

        await expectLater(
          coordinator.getJson('user/workspaces'),
          throwsA(rateLimitedUntil(retryAt)),
        );
        expect(adapter.countOf('GET', 'user/workspaces'), 0);
      },
    );

    test('requests after the window go to the network', () async {
      adapter
        ..on('GET', 'user', (_) => FakeResponse.empty(429))
        ..onJson('GET', 'user/workspaces', {'values': <Object>[]});
      await coordinator.getJson('user').catchError((_) => <String, Object>{});

      harness.clock.advance(const Duration(seconds: 60));

      expect(await coordinator.getJson('user/workspaces'), isNotNull);
    });

    test(
      'a later 429 with a shorter wait does not move retryAt earlier',
      () async {
        final long = adapter.hold('GET', 'a');
        final short = adapter.hold('GET', 'b');
        final first = coordinator.getJson('a');
        final second = coordinator.getJson('b');
        final retryAt = harness.clock.now.add(const Duration(seconds: 120));

        long.complete(FakeResponse.empty(429, headers: {'retry-after': '120'}));
        await expectLater(first, throwsA(rateLimitedUntil(retryAt)));
        short.complete(FakeResponse.empty(429, headers: {'retry-after': '30'}));

        await expectLater(second, throwsA(rateLimitedUntil(retryAt)));
      },
    );

    test(
      'requests queued for a permit fail when a 429 arrives meanwhile',
      () async {
        harness = HttpHarness(maxConcurrentRequests: 1);
        final held = harness.adapter.hold('GET', 'a');
        harness.adapter.onJson('GET', 'b', <String, Object>{});
        final first = harness.coordinator.getJson('a');
        final queued = harness.coordinator.getJson('b');

        held.complete(FakeResponse.empty(429));
        await first.catchError((_) => <String, Object>{});

        await expectLater(queued, throwsA(isA<RateLimited>()));
        expect(harness.adapter.countOf('GET', 'b'), 0);
      },
    );
  });

  group('failure mapping', () {
    final cases = <String, (FakeHandler, Matcher)>{
      '401': ((_) => FakeResponse.empty(401), isA<Unauthorized>()),
      '403 with required scopes': (
        (_) => FakeResponse.json({
          'type': 'error',
          'error': {
            'message':
                'Your credentials lack one or more required '
                'privilege scopes.',
            'detail': {
              'required': ['admin:repository:bitbucket'],
              'granted': ['read:repository:bitbucket'],
            },
          },
        }, status: 403),
        isA<MissingScope>().having((f) => f.requiredScopes, 'requiredScopes', [
          'admin:repository:bitbucket',
        ]),
      ),
      '403 JSON without required scopes': (
        (_) => FakeResponse.json({
          'type': 'error',
          'error': {'message': 'You do not have access to view this.'},
        }, status: 403),
        isA<Forbidden>(),
      ),
      '403 plain text': (
        (_) => FakeResponse.text('Access denied.', status: 403),
        isA<Forbidden>(),
      ),
      '404': ((_) => FakeResponse.json({}, status: 404), isA<NotFound>()),
      '400 with message': (
        (_) => FakeResponse.json({
          'type': 'error',
          'error': {'message': 'You can only approve once.'},
        }, status: 400),
        isA<Rejected>().having(
          (f) => f.message,
          'message',
          'You can only approve once.',
        ),
      ),
      '409 without body': (
        (_) => FakeResponse.empty(409),
        isA<Rejected>().having((f) => f.message, 'message', isNull),
      ),
      '500': ((_) => FakeResponse.empty(500), isA<Server>()),
      '555': ((_) => FakeResponse.empty(555), isA<Server>()),
      'malformed JSON': ((_) => FakeResponse.malformedJson(), isA<Server>()),
      'JSON that is not an object': (
        (_) => FakeResponse.json([1, 2]),
        isA<Server>(),
      ),
      'timeout': (
        (request) => throw FakeBitbucketAdapter.timeout(request),
        isA<Network>(),
      ),
      'connection error': (
        (request) => throw FakeBitbucketAdapter.networkError(request),
        isA<Network>(),
      ),
      'a connection lost mid-way': (
        (request) => throw DioException(
          requestOptions: request,
          error: const SocketException('Connection reset by peer'),
        ),
        isA<Network>(),
      ),
      'an unforeseen error': (
        (request) => throw DioException(
          requestOptions: request,
          error: StateError('unforeseen'),
        ),
        isA<Server>(),
      ),
    };

    for (final MapEntry(key: name, value: (handler, matcher))
        in cases.entries) {
      test('$name maps to the expected failure', () async {
        adapter.on('GET', 'user', handler);

        await expectLater(coordinator.getJson('user'), throwsA(matcher));
      });
    }

    test('a 401 is published on the unauthorized stream', () async {
      adapter.on('GET', 'user', (_) => FakeResponse.empty(401));
      final events = <void>[];
      coordinator.unauthorized.listen(events.add);

      await coordinator.getJson('user').catchError((_) => <String, Object>{});
      await pumpEventQueue();

      expect(events, hasLength(1));
    });

    test('a 401 from another host fails without ending the session', () async {
      const storage = 'https://storage.example.com/logs/step.txt';
      adapter
        ..on(
          'GET',
          'log',
          (_) => FakeResponse.empty(
            HttpStatus.found,
            headers: {'location': storage},
          ),
        )
        ..on('GET', storage, (_) => FakeResponse.empty(401));
      final events = <void>[];
      coordinator.unauthorized.listen(events.add);

      await expectLater(
        coordinator.getRedirectedRange('log', range: 'bytes=0-9'),
        throwsA(isA<Server>()),
      );
      await pumpEventQueue();

      expect(events, isEmpty);
    });
  });

  group('dispose', () {
    test('a request in flight fails with RequestCancelledException', () async {
      adapter.hold('GET', 'user');
      final pending = coordinator.getJson('user');
      await pumpEventQueue();

      coordinator.dispose();

      await expectLater(pending, throwsA(isA<RequestCancelledException>()));
    });

    test('requests after dispose fail without touching the network', () async {
      coordinator.dispose();

      await expectLater(
        coordinator.getJson('user'),
        throwsA(isA<RequestCancelledException>()),
      );
      expect(adapter.requests, isEmpty);
    });
  });
}
