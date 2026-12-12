import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_run_screen.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/meta_line_finder.dart';
import '../../support/sample_account.dart';
import 'pipeline_payloads.dart';

const _api = RepositoryRef(workspace: 'acme', slug: 'api');
const _storage = 'https://logs.example.com/signed/log';

String get _pinsKey => 'acct.${testAccount.uuid}.pins';

void _serveRuns(
  FakeBitbucketAdapter adapter,
  String repository,
  List<Map<String, Object?>> runs,
) => adapter.onJson('GET', pipelinesUrl(repository), {'values': runs});

void _serveRun(FakeBitbucketAdapter adapter) => adapter
  ..onJson(
    'GET',
    pipelineUrl('acme/api', runUuid(12)),
    runJson(number: 12, branch: 'main', result: 'FAILED', seconds: 95),
  )
  ..onJson('GET', pipelineStepsUrl('acme/api', runUuid(12)), {
    'values': [
      stepJson(1, 'Build', seconds: 40),
      stepJson(2, 'Test', result: 'FAILED', seconds: 55),
    ],
  });

Future<AppHarness> _pump(
  WidgetTester tester, {
  required void Function(FakeBitbucketAdapter adapter) serve,
  List<String> pins = const [],
}) => AppHarness.pump(
  tester,
  storedSession: testSession,
  preferences: {if (pins.isNotEmpty) _pinsKey: pins},
  serve: (adapter) {
    serveSampleAccount(adapter);
    serve(adapter);
  },
);

void main() {
  group('repository tab', () {
    testWidgets('lists the latest runs with one request and opens a run', (
      tester,
    ) async {
      final app = await _pump(
        tester,
        serve: (adapter) {
          _serveRuns(adapter, 'acme/api', [
            runJson(number: 12, branch: 'main', result: 'FAILED', seconds: 95),
            runJson(number: 11, pullRequest: 7),
          ]);
          _serveRun(adapter);
        },
      );

      await app.go(const RepoRoute(_api, tab: RepoTab.pipelines).location);

      expect(findMetaLine(['#12', 'main']), findsOneWidget);
      expect(findMetaLine(['#11', 'PR #7']), findsOneWidget);
      expect(find.textContaining('1 min 35 s'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Failed')), findsOneWidget);
      expect(app.adapter.countOf('GET', pipelinesUrl('acme/api')), 1);

      await tester.tap(findMetaLine(['#12', 'main']));
      await tester.pumpAndSettle();
      expect(find.byType(PipelineRunScreen), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('says when the repository has no runs', (tester) async {
      final app = await _pump(
        tester,
        serve: (adapter) => _serveRuns(adapter, 'acme/api', []),
      );

      await app.go(const RepoRoute(_api, tab: RepoTab.pipelines).location);

      expect(find.text('No pipeline runs yet.'), findsOneWidget);
    });

    testWidgets('a repository without Pipelines access shows the failure', (
      tester,
    ) async {
      final app = await _pump(
        tester,
        serve: (adapter) => adapter.on(
          'GET',
          pipelinesUrl('acme/api'),
          (_) => FakeResponse.empty(404),
        ),
      );

      await app.go(const RepoRoute(_api, tab: RepoTab.pipelines).location);

      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('Pipelines destination', () {
    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.text('Pipelines').last);
      await tester.pumpAndSettle();
    }

    testWidgets('without pins explains pinning and asks for nothing', (
      tester,
    ) async {
      final app = await _pump(tester, serve: (_) {});
      final before = app.adapter.requests.length;

      await open(tester);

      expect(
        find.text('Pin a repository to see its pipelines here.'),
        findsOneWidget,
      );
      expect(app.adapter.requests.length, before);
    });

    testWidgets('shows the runs of pinned repositories only, newest first, '
        'one request per pin', (tester) async {
      final app = await _pump(
        tester,
        pins: ['acme/api', 'globex/mobile'],
        serve: (adapter) {
          _serveRuns(adapter, 'acme/api', [
            runJson(number: 12, branch: 'main', day: 3),
            runJson(number: 11, branch: 'main'),
          ]);
          _serveRuns(adapter, 'globex/mobile', [
            runJson(number: 80, branch: 'release', day: 2),
          ]);
        },
      );
      final before = app.adapter.requests.length;

      await open(tester);

      final tops = [
        for (final number in ['#12', '#80', '#11'])
          tester.getTopLeft(find.text(number)).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.text('globex/mobile'), findsOneWidget);
      expect(find.byType(PipelineRunTile), findsNWidgets(3));
      expect(app.adapter.requests.length - before, 2);
    });

    testWidgets('a pinned repository that fails for a reason other than the '
        'API is named too', (tester) async {
      await AppHarness.pump(
        tester,
        storedSession: testSession,
        preferences: {
          _pinsKey: ['acme/api'],
        },
        serve: serveSampleAccount,
        overrides: [
          pipelineRunsProvider(_api)
              .overrideWith((ref) => throw StateError('a programming error')),
        ],
      );

      await open(tester);

      expect(find.text('Could not load: acme/api'), findsOneWidget);
      expect(find.text('No pipeline runs yet.'), findsNothing);
    });

    testWidgets('a pinned repository that fails is named, the others still '
        'show, and retry asks only it again', (tester) async {
      final app = await _pump(
        tester,
        pins: ['acme/api', 'globex/mobile'],
        serve: (adapter) {
          _serveRuns(adapter, 'acme/api', [
            runJson(number: 12, branch: 'main'),
          ]);
          adapter.on(
            'GET',
            pipelinesUrl('globex/mobile'),
            (_) => FakeResponse.empty(503),
          );
        },
      );
      await open(tester);
      expect(find.text('Could not load: globex/mobile'), findsOneWidget);
      expect(findMetaLine(['#12', 'main']), findsOneWidget);

      _serveRuns(app.adapter, 'globex/mobile', [
        runJson(number: 80, branch: 'release'),
      ]);
      final before = app.adapter.requests.length;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Could not load'), findsNothing);
      expect(findMetaLine(['#80', 'release']), findsOneWidget);
      expect(app.adapter.requests.length - before, 1);
    });
  });

  group('run', () {
    testWidgets('shows what it built, how it went and its steps', (
      tester,
    ) async {
      final app = await _pump(tester, serve: _serveRun);

      await app.go(PipelineRunRoute(_api, runUuid(12)).location);

      expect(find.text('Pipeline #12'), findsOneWidget);
      expect(find.text('main'), findsOneWidget);
      expect(find.textContaining('acme/api'), findsOneWidget);
      expect(find.text('Build'), findsOneWidget);
      expect(find.text('40 s'), findsOneWidget);
      expect(find.text('Test'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Failed')), findsNWidgets(2));
    });

    testWidgets('a deleted run shows not found', (tester) async {
      final app = await _pump(
        tester,
        serve: (adapter) => adapter
          ..on(
            'GET',
            pipelineUrl('acme/api', runUuid(12)),
            (_) => FakeResponse.empty(404),
          ),
      );

      await app.go(PipelineRunRoute(_api, runUuid(12)).location);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Steps'), findsNothing);
    });
  });

  group('step log', () {
    final logUrl = stepLogUrl('acme/api', runUuid(12), stepUuid(2));

    void serveLog(FakeBitbucketAdapter adapter) {
      _serveRun(adapter);
      adapter
        ..on(
          'GET',
          logUrl,
          (_) => FakeResponse.empty(307, headers: {'location': _storage}),
        )
        ..on(
          'GET',
          _storage,
          (request) => request.headers['range'] == 'bytes=-262144'
              ? FakeResponse.text(
                  'test failed\nexit code 1\n',
                  status: 206,
                  headers: {'content-range': 'bytes 12-35/36'},
                )
              : FakeResponse.text(
                  'running...\n',
                  status: 206,
                  headers: {'content-range': 'bytes 0-11/36'},
                ),
        );
    }

    Future<AppHarness> openLog(
      WidgetTester tester,
      void Function(FakeBitbucketAdapter adapter) serve,
    ) async {
      final app = await _pump(tester, serve: serve);
      await app.go(PipelineRunRoute(_api, runUuid(12)).location);
      await tester.tap(find.text('Test'));
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('opens at the end of the log and loads earlier lines on '
        'request', (tester) async {
      final app = await openLog(tester, serveLog);

      expect(find.text('exit code 1'), findsOneWidget);
      expect(find.text('running...'), findsNothing);

      await tester.tap(find.text('Load earlier lines'));
      await tester.pumpAndSettle();

      expect(find.text('running...'), findsOneWidget);
      expect(find.text('exit code 1'), findsOneWidget);
      expect(find.text('Load earlier lines'), findsNothing);
      expect(app.adapter.requests.last.headers['range'], 'bytes=0-11');
    });

    testWidgets('a step that has not started says it has no log yet', (
      tester,
    ) async {
      await openLog(tester, (adapter) {
        _serveRun(adapter);
        adapter.on('GET', logUrl, (_) => FakeResponse.empty(404));
      });

      expect(find.text('This step has no log yet.'), findsOneWidget);
    });

    testWidgets('earlier lines that fail to load keep what is shown', (
      tester,
    ) async {
      final app = await openLog(tester, serveLog);
      app.adapter.on('GET', logUrl, (_) => FakeResponse.empty(503));

      await tester.tap(find.text('Load earlier lines'));
      await tester.pumpAndSettle();

      expect(find.text('exit code 1'), findsOneWidget);
      expect(
        find.text('Bitbucket had a problem answering. Try again.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
