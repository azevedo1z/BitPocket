import 'dart:async';
import 'dart:convert';

import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/pipelines/presentation/pipeline_run_screen.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_thread_card.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_screen.dart';
import 'package:bitpocket/features/pull_requests/presentation/status_icons.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/gestures.dart';
import '../../support/meta_line_finder.dart';
import '../../support/sample_account.dart';
import '../pipelines/pipeline_payloads.dart';

Map<String, dynamic> _detail({String? myState, String state = 'OPEN'}) {
  final detail = fixture('pullrequest_detail')..['state'] = state;
  for (final participant in detail['participants'] as List<dynamic>) {
    final user = (participant as Map<String, dynamic>)['user'] as Map;
    if (user['uuid'] == testAccount.uuid) participant['state'] = myState;
  }
  return detail;
}

const _passingBuild = [
  {'state': 'SUCCESSFUL'},
];

void _servePullRequest(
  FakeBitbucketAdapter adapter, {
  Map<String, dynamic>? detail,
  List<Map<String, Object?>> checks = _passingBuild,
}) {
  serveSampleAccount(adapter);
  adapter
    ..onJson('GET', pullRequestUrl(webAppFullName, 42), detail ?? _detail())
    ..onJson(
      'GET',
      activityUrl(webAppFullName, 42),
      fixture('pullrequest_activity'),
    )
    ..onJson('GET', commentsUrl(webAppFullName, 42), emptyPage)
    ..onJson(
      'GET',
      diffstatUrl(webAppFullName, 42),
      fixture('pullrequest_diffstat'),
    )
    ..onJson('GET', buildChecksUrl(webAppFullName, 42), {'values': checks});
}

Future<AppHarness> _open(
  WidgetTester tester, {
  Map<String, dynamic>? detail,
  List<Map<String, Object?>> checks = _passingBuild,
}) async {
  final app = await AppHarness.pump(
    tester,
    storedSession: testSession,
    serve: (adapter) =>
        _servePullRequest(adapter, detail: detail, checks: checks),
  );
  await app.go(const PullRequestRoute(webApp, 42).location);
  return app;
}

Future<void> _openReviewers(WidgetTester tester) async {
  await tester.tap(find.text('Reviewers'));
  await tester.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(20, 20));
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder target) =>
    tester.scrollUntilVisible(
      target,
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );

Finder get _approvedByMe => find.bySemanticsLabel(RegExp('You approved'));

Finder get _approveButton => find.widgetWithText(FilledButton, 'Approve');

Future<void> _chooseMoreAction(WidgetTester tester, String action) async {
  await tester.tap(find.byTooltip('More actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
}

Future<void> _openMergeDialog(
  WidgetTester tester,
  AppHarness app, {
  List<String> strategies = const ['merge_commit', 'squash'],
}) async {
  app.adapter.onJson('GET', branchUrl(webAppFullName, 'main'), {
    'merge_strategies': strategies,
    'default_merge_strategy': ?strategies.lastOrNull,
  });
  await _chooseMoreAction(tester, 'Merge');
}

Future<void> _openDeclineDialog(WidgetTester tester) =>
    _chooseMoreAction(tester, 'Decline');

Future<void> _decline(WidgetTester tester) async {
  await _openDeclineDialog(tester);
  await tester.tap(find.widgetWithText(FilledButton, 'Decline'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opens from the Inbox, full height, without the bottom bar', (
    tester,
  ) async {
    await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        _servePullRequest(adapter);
        serveReviewing(adapter, {
          webAppFullName: fixture('pullrequests_reviewing'),
        });
        adapter.onJson('GET', statusesUrl(webAppFullName, 40), emptyPage);
      },
    );

    await tester.tap(find.text('Add retry button to the error view'));
    await tester.pumpAndSettle();

    expect(find.byType(PullRequestScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('shows branches, Jira issues, reviewers, build and activity', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await _open(tester);

    expect(
      find.text('APP-12 Add retry button to the error view'),
      findsOneWidget,
    );
    expect(find.text('feature/APP-12-retry'), findsOneWidget);
    expect(find.text('main'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Ana Author wants to merge feature/APP-12-retry into main',
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(ExcludeSemantics),
        matching: find.text('Ana Author'),
      ),
      findsOneWidget,
    );
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Files changed'), findsOneWidget);
    expect(
      find.text('4 files  +2503  \u2212602', findRichText: true),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('Build passed')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Bruno Builder: Approved')),
      findsOneWidget,
    );

    await _openReviewers(tester);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Bruno Builder'),
        matching: find.byIcon(Icons.thumb_up_alt_rounded),
      ),
      findsOneWidget,
    );
    await _closeSheet(tester);

    await tester.tap(find.widgetWithText(TextButton, 'OPS-3'));
    expect(app.links.opened, [
      Uri.parse('https://example.atlassian.net/browse/OPS-3'),
    ]);

    await _scrollTo(tester, find.text('Carla Critic requested changes'));
    expect(find.text('Ana Author commented'), findsOneWidget);
    expect(find.text('Bruno Builder approved'), findsOneWidget);
    semantics.dispose();
  });

  group('the build status', () {
    Map<String, Object?> check(String name, String state, {int? pipeline}) => {
      'name': name,
      'state': state,
      'url': pipeline == null
          ? 'https://sonar.example.com/dashboard'
          : 'https://bitbucket.org/acme/web-app/pipelines/results/$pipeline',
    };

    void serveRun(FakeBitbucketAdapter adapter, int number) => adapter
      ..onJson('GET', pipelinesUrl(webAppFullName), {
        'values': [
          runJson(number: 9, branch: 'main'),
          runJson(number: number, pullRequest: 42),
        ],
      })
      ..onJson(
        'GET',
        pipelineUrl(webAppFullName, runUuid(number)),
        runJson(number: number, pullRequest: 42),
      )
      ..onJson(
        'GET',
        pipelineStepsUrl(webAppFullName, runUuid(number)),
        emptyPage,
      );

    testWidgets('opens its pipeline when the pipeline is the only check', (
      tester,
    ) async {
      final app = await _open(
        tester,
        checks: [check('Pipeline', 'SUCCESSFUL', pipeline: 8)],
      );
      serveRun(app.adapter, 8);

      await tester.tap(find.bySemanticsLabel(RegExp('Build passed')));
      await tester.pumpAndSettle();

      expect(find.byType(PipelineRunScreen), findsOneWidget);
      expect(find.text('Pipeline #8'), findsOneWidget);
    });

    testWidgets('is the worst of its checks', (tester) async {
      await _open(
        tester,
        checks: [
          check('Pipeline', 'SUCCESSFUL', pipeline: 8),
          check('SonarCloud', 'FAILED'),
        ],
      );

      expect(find.bySemanticsLabel(RegExp('Build failed')), findsOneWidget);
    });

    testWidgets('opens without asking Bitbucket for the checks again', (
      tester,
    ) async {
      final app = await _open(tester);

      await tester.tap(find.bySemanticsLabel(RegExp('Build passed')));
      await tester.pumpAndSettle();

      expect(app.adapter.countOf('GET', buildChecksUrl(webAppFullName, 42)), 1);
    });

    testWidgets('lists every check when there are several, so a failure '
        'has a name', (tester) async {
      final app = await _open(
        tester,
        checks: [
          check('Pipeline', 'SUCCESSFUL', pipeline: 8),
          check('SonarCloud', 'FAILED'),
        ],
      );
      serveRun(app.adapter, 8);

      await tester.tap(find.bySemanticsLabel(RegExp('Build failed')));
      await tester.pumpAndSettle();

      expect(find.text('Pipeline'), findsOneWidget);
      expect(find.text('SonarCloud'), findsOneWidget);
      expect(find.byType(PipelineRunScreen), findsNothing);

      await tester.tap(find.text('Pipeline'));
      await tester.pumpAndSettle();

      expect(find.text('Pipeline #8'), findsOneWidget);
    });

    testWidgets('a check that is not a pipeline opens nothing', (tester) async {
      final app = await _open(
        tester,
        checks: [
          check('Pipeline', 'SUCCESSFUL', pipeline: 8),
          check('SonarCloud', 'FAILED'),
        ],
      );
      await tester.tap(find.bySemanticsLabel(RegExp('Build failed')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('SonarCloud'));
      await tester.pumpAndSettle();

      expect(find.text('SonarCloud'), findsOneWidget);
      expect(find.byType(PipelineRunScreen), findsNothing);
      expect(app.adapter.countOf('GET', pipelinesUrl(webAppFullName)), 0);
    });

    testWidgets('says so when the pipeline is not among the recent runs', (
      tester,
    ) async {
      final app = await _open(
        tester,
        checks: [check('Pipeline', 'SUCCESSFUL', pipeline: 3)],
      );
      app.adapter.onJson('GET', pipelinesUrl(webAppFullName), {
        'values': [runJson(number: 9, branch: 'main')],
      });

      await tester.tap(find.bySemanticsLabel(RegExp('Build passed')));
      await tester.pumpAndSettle();

      expect(
        find.text('This pipeline is not among the recent runs.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('at the largest text size the review actions keep their full '
      'labels', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _open(tester);

    for (final label in ['Approve', 'Request changes']) {
      expect(
        tester
            .renderObject<RenderParagraph>(find.text(label))
            .didExceedMaxLines,
        isFalse,
        reason: label,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('says when nobody reviews it', (tester) async {
    await _open(tester, detail: _detail()..['participants'] = <Object>[]);

    expect(find.text('No reviewers'), findsOneWidget);
    expect(find.byType(ReviewStateIcon), findsNothing);
  });

  testWidgets('says when there are no comments', (tester) async {
    await _open(tester);

    await _scrollTo(tester, find.text('No comments yet.'));

    expect(find.byType(CommentThreadCard), findsNothing);
  });

  testWidgets('activity that fails to load offers a retry', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        _servePullRequest(adapter);
        adapter.on(
          'GET',
          activityUrl(webAppFullName, 42),
          (_) => FakeResponse.empty(503),
        );
      },
    );
    await app.go(const PullRequestRoute(webApp, 42).location);
    await _scrollTo(
      tester,
      find.text('Bitbucket had a problem answering. Try again.'),
    );
    app.adapter.onJson(
      'GET',
      activityUrl(webAppFullName, 42),
      fixture('pullrequest_activity'),
    );

    await tester.ensureVisible(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Ana Author commented'), findsOneWidget);
    expect(
      find.text('Bitbucket had a problem answering. Try again.'),
      findsNothing,
    );
  });

  testWidgets('shows the description', (tester) async {
    await _open(tester);

    expect(
      find.text(
        'Shows a retry button. Follow-up in OPS-3.',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('approve sends one request, blocks repeats and reloads', (
    tester,
  ) async {
    final app = await _open(tester);
    final approve = app.adapter.hold(
      'POST',
      pullRequestActionUrl(webAppFullName, 42, 'approve'),
    );

    await tester.tap(_approveButton);
    await tester.pump();
    await tester.tap(_approveButton);
    await tester.pump();
    expect(tester.widget<FilledButton>(_approveButton).onPressed, isNull);

    app.adapter.onJson(
      'GET',
      pullRequestUrl(webAppFullName, 42),
      _detail(myState: 'approved'),
    );
    approve.complete(FakeResponse.json({'approved': true}));
    await tester.pumpAndSettle();

    expect(
      app.adapter.countOf(
        'POST',
        pullRequestActionUrl(webAppFullName, 42, 'approve'),
      ),
      1,
    );
    expect(find.text('Approved'), findsOneWidget);
    expect(app.adapter.countOf('GET', pullRequestUrl(webAppFullName, 42)), 2);
  });

  testWidgets('a review action does not load the comments again', (
    tester,
  ) async {
    final app = await _open(tester);
    app.adapter
      ..onJson('POST', pullRequestActionUrl(webAppFullName, 42, 'approve'), {
        'approved': true,
      })
      ..onJson(
        'GET',
        pullRequestUrl(webAppFullName, 42),
        _detail(myState: 'approved'),
      );

    await tester.tap(_approveButton);
    await tester.pumpAndSettle();

    expect(find.text('Approved'), findsOneWidget);
    expect(app.adapter.countOf('GET', commentsUrl(webAppFullName, 42)), 1);
  });

  testWidgets('pulling to refresh loads the comments and the build again', (
    tester,
  ) async {
    final app = await _open(tester);

    await pullToRefresh(tester, find.byType(ListView));
    await tester.pumpAndSettle();

    expect(app.adapter.countOf('GET', commentsUrl(webAppFullName, 42)), 2);
    expect(app.adapter.countOf('GET', buildChecksUrl(webAppFullName, 42)), 2);
  });

  testWidgets('comments that fail to load offer a retry', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        _servePullRequest(adapter);
        adapter.on(
          'GET',
          commentsUrl(webAppFullName, 42),
          (_) => FakeResponse.empty(403),
        );
      },
    );
    await app.go(const PullRequestRoute(webApp, 42).location);
    app.adapter.onJson('GET', commentsUrl(webAppFullName, 42), emptyPage);

    await _scrollTo(tester, find.text('Comments'));
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(find.text('No comments yet.'), findsOneWidget);
  });

  testWidgets('after an action the bar waits for the reloaded pull request', (
    tester,
  ) async {
    final app = await _open(tester);
    app.adapter.onJson(
      'POST',
      pullRequestActionUrl(webAppFullName, 42, 'approve'),
      {'approved': true},
    );
    final reload = app.adapter.hold('GET', pullRequestUrl(webAppFullName, 42));

    await tester.tap(_approveButton);
    await tester.pump();
    await tester.pump();

    expect(tester.widget<FilledButton>(_approveButton).onPressed, isNull);
    reload.complete(FakeResponse.json(_detail(myState: 'approved')));
    await tester.pumpAndSettle();
    expect(find.text('Approved'), findsOneWidget);
  });

  testWidgets('an action that fails while the diff is open is still reported, '
      'once', (tester) async {
    final app = await _open(tester);
    app.adapter.onJson('GET', diffstatUrl(webAppFullName, 42), emptyPage);
    final approve = app.adapter.hold(
      'POST',
      pullRequestActionUrl(webAppFullName, 42, 'approve'),
    );

    await tester.tap(_approveButton);
    await tester.pump();
    await tester.tap(find.text('Files changed'));
    await tester.pumpAndSettle();
    approve.complete(
      FakeResponse.json({
        'error': {'message': 'You already approved this pull request.'},
      }, status: 409),
    );
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(
      find.text('You already approved this pull request.'),
      findsOneWidget,
    );
  });

  testWidgets('no second comment can start while one is being sent', (
    tester,
  ) async {
    final app = await _open(tester);
    final sending = app.adapter.hold(
      'POST',
      pullRequestActionUrl(webAppFullName, 42, 'comments'),
    );

    await tester.tap(find.byTooltip('Comment'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'First.');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.add_comment_rounded),
          )
          .onPressed,
      isNull,
    );
    sending.complete(FakeResponse.json({'id': 500}));
    await tester.pumpAndSettle();
  });

  testWidgets('an approval given without being a listed reviewer can be '
      'removed', (tester) async {
    final detail = _detail(myState: 'approved');
    for (final participant in detail['participants'] as List<dynamic>) {
      final user = (participant as Map<String, dynamic>)['user'] as Map;
      if (user['uuid'] == testAccount.uuid) participant['role'] = 'PARTICIPANT';
    }
    final app = await _open(tester, detail: detail);
    final approveUrl = pullRequestActionUrl(webAppFullName, 42, 'approve');
    app.adapter.on('DELETE', approveUrl, (_) => FakeResponse.empty(204));
    await _openReviewers(tester);
    expect(find.text('Test Reviewer'), findsOneWidget);
    await _closeSheet(tester);

    await tester.tap(find.text('Approved'));
    await tester.pumpAndSettle();

    expect(app.adapter.countOf('DELETE', approveUrl), 1);
  });

  testWidgets('remove approval sends a DELETE', (tester) async {
    final app = await _open(tester, detail: _detail(myState: 'approved'));
    app.adapter.on(
      'DELETE',
      pullRequestActionUrl(webAppFullName, 42, 'approve'),
      (_) => FakeResponse.empty(204),
    );

    await tester.tap(find.text('Approved'));
    await tester.pumpAndSettle();

    expect(
      app.adapter.countOf(
        'DELETE',
        pullRequestActionUrl(webAppFullName, 42, 'approve'),
      ),
      1,
    );
  });

  testWidgets('request changes sends a POST and the bar then offers to '
      'remove it', (tester) async {
    final app = await _open(tester);
    final requestChangesUrl = pullRequestActionUrl(
      webAppFullName,
      42,
      'request-changes',
    );
    app.adapter
      ..onJson('POST', requestChangesUrl, <String, Object>{})
      ..onJson(
        'GET',
        pullRequestUrl(webAppFullName, 42),
        _detail(myState: 'changes_requested'),
      );

    await tester.tap(find.text('Request changes'));
    await tester.pumpAndSettle();

    expect(app.adapter.countOf('POST', requestChangesUrl), 1);
    expect(find.text('Changes requested'), findsOneWidget);
    expect(find.text('Request changes'), findsNothing);
  });

  testWidgets('remove change request sends a DELETE', (tester) async {
    final app = await _open(
      tester,
      detail: _detail(myState: 'changes_requested'),
    );
    final requestChangesUrl = pullRequestActionUrl(
      webAppFullName,
      42,
      'request-changes',
    );
    app.adapter.on('DELETE', requestChangesUrl, (_) => FakeResponse.empty(204));

    await tester.tap(find.text('Changes requested'));
    await tester.pumpAndSettle();

    expect(app.adapter.countOf('DELETE', requestChangesUrl), 1);
  });

  testWidgets('an action the user has no permission for says so', (
    tester,
  ) async {
    final app = await _open(tester);
    app.adapter.on(
      'POST',
      pullRequestActionUrl(webAppFullName, 42, 'approve'),
      (_) => FakeResponse.empty(403),
    );

    await tester.tap(_approveButton);
    await tester.pumpAndSettle();

    expect(
      find.text('You do not have permission to see this.'),
      findsOneWidget,
    );
    expect(_approveButton, findsOneWidget);
  });

  testWidgets("a refused action shows Bitbucket's reason", (tester) async {
    final app = await _open(tester);
    app.adapter.on(
      'POST',
      pullRequestActionUrl(webAppFullName, 42, 'request-changes'),
      (_) => FakeResponse.json({
        'type': 'error',
        'error': {'message': 'You cannot request changes on your own PR.'},
      }, status: 400),
    );

    await tester.tap(find.text('Request changes'));
    await tester.pumpAndSettle();

    expect(
      find.text('You cannot request changes on your own PR.'),
      findsOneWidget,
    );
  });

  testWidgets('decline asks first and sends nothing when cancelled', (
    tester,
  ) async {
    final app = await _open(tester);
    final declineUrl = pullRequestActionUrl(webAppFullName, 42, 'decline');
    app.adapter.onJson('POST', declineUrl, <String, Object>{});

    await _openDeclineDialog(tester);
    expect(find.text('Decline this pull request?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(app.adapter.countOf('POST', declineUrl), 0);

    await _decline(tester);
    expect(app.adapter.countOf('POST', declineUrl), 1);
  });

  group('lists behind the pull request follow the action without a reload', () {
    void serveInbox(FakeBitbucketAdapter adapter) {
      _servePullRequest(adapter, detail: _detail(myState: 'approved'));
      serveReviewing(adapter, {
        webAppFullName: fixture('pullrequests_reviewing'),
      });
      adapter
        ..onJson('GET', statusesUrl(webAppFullName, 42), emptyPage)
        ..onJson('GET', statusesUrl(webAppFullName, 40), emptyPage);
    }

    Future<AppHarness> openFromInbox(WidgetTester tester) async {
      final app = await AppHarness.pump(
        tester,
        storedSession: testSession,
        serve: serveInbox,
      );
      expect(_approvedByMe, findsOneWidget);
      await tester.tap(find.text('Add retry button to the error view'));
      await tester.pumpAndSettle();
      return app;
    }

    int reviewingRequests(AppHarness app) => app.adapter.countOf(
      'GET',
      reviewingUrl(webAppFullName, testAccount.uuid),
    );

    testWidgets('removing the approval clears it on the Inbox row', (
      tester,
    ) async {
      final app = await openFromInbox(tester);
      app.adapter
        ..on(
          'DELETE',
          pullRequestActionUrl(webAppFullName, 42, 'approve'),
          (_) => FakeResponse.empty(204),
        )
        ..onJson('GET', pullRequestUrl(webAppFullName, 42), _detail());

      await tester.tap(find.text('Approved'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(_approvedByMe, findsNothing);
      expect(find.text('Add retry button to the error view'), findsOneWidget);
      expect(reviewingRequests(app), 1);
    });

    testWidgets('a repository that finishes loading afterwards does not '
        'bring the approval back', (tester) async {
      late Completer<FakeResponse> slowRepository;
      final app = await AppHarness.pump(
        tester,
        storedSession: testSession,
        settle: false,
        serve: (adapter) {
          serveInbox(adapter);
          slowRepository = adapter.hold(
            'GET',
            reviewingUrl('acme/api', testAccount.uuid),
          );
        },
      );
      await tester.tap(find.text('Add retry button to the error view'));
      await tester.pumpAndSettle();
      app.adapter
        ..on(
          'DELETE',
          pullRequestActionUrl(webAppFullName, 42, 'approve'),
          (_) => FakeResponse.empty(204),
        )
        ..onJson('GET', pullRequestUrl(webAppFullName, 42), _detail());

      await tester.tap(find.text('Approved'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await pumpFor(tester);
      expect(_approvedByMe, findsNothing);
      slowRepository.complete(FakeResponse.json(emptyPage));
      await tester.pumpAndSettle();

      expect(_approvedByMe, findsNothing);
    });

    testWidgets('declining removes the row from the Inbox', (tester) async {
      final app = await openFromInbox(tester);
      app.adapter
        ..onJson(
          'POST',
          pullRequestActionUrl(webAppFullName, 42, 'decline'),
          <String, Object>{},
        )
        ..onJson(
          'GET',
          pullRequestUrl(webAppFullName, 42),
          _detail(state: 'DECLINED'),
        );

      await _decline(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Add retry button to the error view'), findsNothing);
      expect(find.text('Rename the settings keys'), findsOneWidget);
      expect(reviewingRequests(app), 1);
    });

    testWidgets("declining reloads the repository's open pull requests", (
      tester,
    ) async {
      final app = await AppHarness.pump(
        tester,
        storedSession: testSession,
        serve: (adapter) {
          _servePullRequest(adapter);
          adapter.onJson(
            'GET',
            openPullRequestsUrl(webAppFullName),
            fixture('pullrequests_open'),
          );
        },
      );
      await app.go(const RepoRoute(webApp).location);
      await tester.tap(find.text('Add retry button to the error view'));
      await tester.pumpAndSettle();
      app.adapter
        ..onJson(
          'POST',
          pullRequestActionUrl(webAppFullName, 42, 'decline'),
          <String, Object>{},
        )
        ..onJson(
          'GET',
          pullRequestUrl(webAppFullName, 42),
          _detail(state: 'DECLINED'),
        )
        ..onJson('GET', openPullRequestsUrl(webAppFullName), emptyPage);

      await _decline(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('No open pull requests.'), findsOneWidget);
    });
  });

  testWidgets('merge offers only what the branch allows, preselects its '
      'default and sends the choice', (tester) async {
    final app = await _open(tester);
    final mergeUrl = pullRequestActionUrl(webAppFullName, 42, 'merge');
    app.adapter.onJson('POST', mergeUrl, <String, Object>{});
    expect(app.adapter.countOf('GET', branchUrl(webAppFullName, 'main')), 0);

    await _openMergeDialog(tester, app);

    expect(findMetaLine(['Build passed', '1 approval']), findsOneWidget);
    expect(find.text('Merge commit'), findsOneWidget);
    expect(find.text('Squash'), findsOneWidget);
    expect(find.text('Fast forward'), findsNothing);
    expect(find.byType(RadioListTile<MergeStrategy>), findsNWidgets(2));
    await tester.tap(find.widgetWithText(FilledButton, 'Merge'));
    await tester.pumpAndSettle();

    final sent = app.adapter.requests.singleWhere(
      (request) => request.method == 'POST',
    );
    expect(jsonDecode(jsonEncode(sent.data)), {
      'type': 'pullrequest',
      'merge_strategy': 'squash',
    });
  });

  testWidgets('merge is not offered when the branch allows no strategy', (
    tester,
  ) async {
    final app = await _open(tester);

    await _openMergeDialog(tester, app, strategies: const []);

    expect(find.text('This branch allows no merge strategy.'), findsOneWidget);
    expect(find.byType(RadioListTile<MergeStrategy>), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Merge'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('merge sends nothing when cancelled', (tester) async {
    final app = await _open(tester);
    final mergeUrl = pullRequestActionUrl(webAppFullName, 42, 'merge');
    app.adapter.onJson('POST', mergeUrl, <String, Object>{});
    await _openMergeDialog(tester, app);
    expect(find.text('Merge pull request'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Merge pull request'), findsNothing);
    expect(app.adapter.countOf('POST', mergeUrl), 0);
  });

  testWidgets("a refused merge shows Bitbucket's reason and leaves the pull "
      'request open', (tester) async {
    final app = await _open(tester);
    app.adapter.on(
      'POST',
      pullRequestActionUrl(webAppFullName, 42, 'merge'),
      (_) => FakeResponse.json({
        'type': 'error',
        'error': {'message': 'This pull request has conflicts.'},
      }, status: 409),
    );
    await _openMergeDialog(tester, app);

    await tester.tap(find.widgetWithText(FilledButton, 'Merge'));
    await tester.pumpAndSettle();

    expect(find.text('This pull request has conflicts.'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(app.adapter.countOf('GET', pullRequestUrl(webAppFullName, 42)), 1);
  });

  testWidgets('a merged pull request has no actions', (tester) async {
    await _open(tester, detail: _detail(state: 'MERGED'));

    expect(find.text('Merged'), findsOneWidget);
    expect(_approveButton, findsNothing);
  });

  testWidgets('a deleted pull request shows not found', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        serveSampleAccount(adapter);
        adapter.on(
          'GET',
          pullRequestUrl(webAppFullName, 99),
          (_) => FakeResponse.empty(404),
        );
      },
    );

    await app.go(const PullRequestRoute(webApp, 99).location);

    expect(find.text('Not found. It may have been deleted.'), findsOneWidget);
  });

  testWidgets('without a connection it says so and offers a retry', (
    tester,
  ) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        serveSampleAccount(adapter);
        adapter.on(
          'GET',
          pullRequestUrl(webAppFullName, 42),
          (request) => throw FakeBitbucketAdapter.networkError(request),
        );
      },
    );

    await app.go(const PullRequestRoute(webApp, 42).location);

    expect(
      find.text('No connection to Bitbucket. Check your network.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
  });
}
