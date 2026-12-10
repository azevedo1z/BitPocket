import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/features/pipelines/data/bitbucket_pipeline_repository.dart';
import 'package:bitpocket/features/pipelines/data/pipeline_dtos.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/http_harness.dart';
import 'pipeline_payloads.dart';

const _repo = 'acme/api';
const _api = RepositoryRef(workspace: 'acme', slug: 'api');
const _storage = 'https://logs.example.com/signed/log?signature=abc';

void main() {
  late HttpHarness harness;
  late BitbucketPipelineRepository repository;

  setUp(() {
    harness = HttpHarness();
    repository = BitbucketPipelineRepository(
      PageIterator(harness.coordinator),
      harness.coordinator,
    );
  });

  group('a state', () {
    const cases = {
      ('PENDING', null, null): PipelineStatus.pending,
      ('IN_PROGRESS', null, 'RUNNING'): PipelineStatus.running,
      ('IN_PROGRESS', null, 'PAUSED'): PipelineStatus.paused,
      ('IN_PROGRESS', null, null): PipelineStatus.running,
      ('COMPLETED', 'SUCCESSFUL', null): PipelineStatus.successful,
      ('COMPLETED', 'FAILED', null): PipelineStatus.failed,
      ('COMPLETED', 'ERROR', null): PipelineStatus.failed,
      ('COMPLETED', 'STOPPED', null): PipelineStatus.stopped,
      ('COMPLETED', 'EXPIRED', null): PipelineStatus.stopped,
      ('COMPLETED', 'NOT_RUN', null): PipelineStatus.notRun,
      ('COMPLETED', 'SOMETHING_NEW', null): PipelineStatus.unknown,
      ('SOMETHING_NEW', null, null): PipelineStatus.unknown,
      (null, null, null): PipelineStatus.unknown,
    };

    for (final MapEntry(key: (state, result, stage), value: expected)
        in cases.entries) {
      test('$state / $result / $stage is ${expected.name}', () {
        final dto = PipelineStateDto(
          name: state,
          result: PipelineNameDto(name: result),
          stage: PipelineNameDto(name: stage),
        );

        expect(dto.toStatus(), expected);
      });
    }

    test('that is missing is unknown', () {
      expect(null.toStatus(), PipelineStatus.unknown);
    });
  });

  test('a storage that answers with an earlier chunk is asked for the chunk '
      'that ends where the shown part starts', () async {
    const logUrlPath = 'https://logs.example.com/signed/far?signature=abc';
    harness.adapter
      ..on(
        'GET',
        stepLogUrl(_repo, runUuid(1), stepUuid(1)),
        (_) => FakeResponse.empty(307, headers: {'location': logUrlPath}),
      )
      ..on(
        'GET',
        logUrlPath,
        (request) => FakeResponse.text(
          'x',
          status: 206,
          headers: {
            'content-range': request.headers['range'] == 'bytes=-262144'
                ? 'bytes 300000-300000/300001'
                : 'bytes 37856-299999/300001',
          },
        ),
      );

    final end = await repository.stepLog(_api, runUuid(1), stepUuid(1));
    await repository.stepLog(_api, runUuid(1), stepUuid(1), before: end);

    expect(
      harness.adapter.requests.last.headers['range'],
      'bytes=37856-299999',
    );
  });

  test('runs maps status, trigger, duration and each kind of target', () async {
    harness.adapter.onJson('GET', pipelinesUrl(_repo), {
      'values': [
        runJson(number: 12, branch: 'main', result: 'FAILED', seconds: 95),
        runJson(number: 11, pullRequest: 7, trigger: 'MANUAL'),
        runJson(number: 10, tag: 'v1.0', inProgress: true),
        runJson(number: 9),
      ],
    });

    final runs = await repository.runs(_api);

    expect(
      [
        for (final run in runs)
          (run.buildNumber, run.status, run.trigger, run.duration),
      ],
      const [
        (
          12,
          PipelineStatus.failed,
          PipelineTrigger.push,
          Duration(seconds: 95),
        ),
        (11, PipelineStatus.successful, PipelineTrigger.manual, null),
        (10, PipelineStatus.running, PipelineTrigger.push, null),
        (9, PipelineStatus.successful, PipelineTrigger.push, null),
      ],
    );
    expect(runs[0].target, isA<BranchTarget>());
    expect((runs[1].target as PullRequestTarget).id, 7);
    expect((runs[2].target as RefTarget).name, 'v1.0');
    expect(runs[3].target, isA<UnknownTarget>());
    expect(runs.first.repository, _api);
  });

  test('a run without its number is a Server failure', () async {
    harness.adapter.onJson('GET', pipelinesUrl(_repo), {
      'values': [runJson(number: 1)..remove('build_number')],
    });

    await expectLater(repository.runs(_api), throwsA(isA<Server>()));
  });

  test('steps maps names, statuses and durations', () async {
    harness.adapter.onJson('GET', pipelineStepsUrl(_repo, runUuid(1)), {
      'values': [
        stepJson(1, 'Build', seconds: 40),
        stepJson(2, 'Deploy', result: 'NOT_RUN'),
      ],
    });

    final steps = await repository.steps(_api, runUuid(1));

    expect(
      [for (final step in steps) (step.name, step.status, step.duration)],
      const [
        ('Build', PipelineStatus.successful, Duration(seconds: 40)),
        ('Deploy', PipelineStatus.notRun, null),
      ],
    );
  });

  group('step log', () {
    final logUrl = stepLogUrl(_repo, runUuid(1), stepUuid(1));

    void redirectToStorage() => harness.adapter.on(
      'GET',
      logUrl,
      (_) => FakeResponse.empty(307, headers: {'location': _storage}),
    );

    test('reads the end of the log from the signed storage URL, which gets '
        'the range and never the credentials', () async {
      redirectToStorage();
      harness.adapter.on(
        'GET',
        _storage,
        (_) => FakeResponse.text(
          'last line\n',
          status: 206,
          headers: {'content-range': 'bytes 990-999/1000'},
        ),
      );

      final log = await repository.stepLog(_api, runUuid(1), stepUuid(1));

      final [toApi, toStorage] = harness.adapter.requests;
      expect(toApi.headers, contains('Authorization'));
      expect(toStorage.uri.host, 'logs.example.com');
      expect(toStorage.headers, isNot(contains('Authorization')));
      expect(toStorage.headers['range'], 'bytes=-262144');
      expect(log.lines, ['last line']);
      expect((log.firstByte, log.hasEarlier), (990, true));
    });

    test(
      'an earlier chunk is asked for by its bytes and put in front',
      () async {
        redirectToStorage();
        harness.adapter.on(
          'GET',
          _storage,
          (request) => FakeResponse.text(
            request.headers['range'] == 'bytes=0-5' ? 'first\n' : 'last\n',
            status: 206,
            headers: {
              'content-range': request.headers['range'] == 'bytes=0-5'
                  ? 'bytes 0-5/11'
                  : 'bytes 6-10/11',
            },
          ),
        );

        final end = await repository.stepLog(_api, runUuid(1), stepUuid(1));
        final whole = await repository.stepLog(
          _api,
          runUuid(1),
          stepUuid(1),
          before: end,
        );

        expect(end.lines, ['last']);
        expect(whole.lines, ['first', 'last']);
        expect(whole.hasEarlier, isFalse);
      },
    );

    test('a storage that ignores the range gives the whole log', () async {
      redirectToStorage();
      harness.adapter.on('GET', _storage, (_) => FakeResponse.text('all\n'));

      final log = await repository.stepLog(_api, runUuid(1), stepUuid(1));

      expect(log.lines, ['all']);
      expect(log.hasEarlier, isFalse);
    });

    test('an empty log file is an empty log', () async {
      redirectToStorage();
      harness.adapter.on('GET', _storage, (_) => FakeResponse.empty(416));

      final log = await repository.stepLog(_api, runUuid(1), stepUuid(1));

      expect(log.isEmpty, isTrue);
    });

    test('a step that has not started has an empty log', () async {
      harness.adapter.on('GET', logUrl, (_) => FakeResponse.empty(404));

      final log = await repository.stepLog(_api, runUuid(1), stepUuid(1));

      expect(log.isEmpty, isTrue);
    });

    test('a redirect to anything but https is refused', () async {
      harness.adapter.on(
        'GET',
        logUrl,
        (_) => FakeResponse.empty(
          307,
          headers: {'location': 'http://logs.example.com/log'},
        ),
      );

      await expectLater(
        repository.stepLog(_api, runUuid(1), stepUuid(1)),
        throwsA(isA<Server>()),
      );
      expect(harness.adapter.requests, hasLength(1));
    });

    test('an expired storage link is a failure, not a sign-out', () async {
      redirectToStorage();
      harness.adapter.on('GET', _storage, (_) => FakeResponse.empty(403));

      await expectLater(
        repository.stepLog(_api, runUuid(1), stepUuid(1)),
        throwsA(isA<Forbidden>()),
      );
    });
  });
}
