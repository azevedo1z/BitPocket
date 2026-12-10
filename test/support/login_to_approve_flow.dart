import 'package:bitpocket/features/pull_requests/presentation/pull_request_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_harness.dart';
import 'bitbucket_routes.dart';
import 'fake_bitbucket_adapter.dart';
import 'fixtures.dart';
import 'sample_account.dart';

const _repo = 'acme/web-app';

void _serveAccountWithOnePullRequest(FakeBitbucketAdapter adapter) {
  serveSampleRepositories(adapter);
  serveReviewing(adapter, {_repo: fixture('pullrequests_reviewing')});
  adapter
    ..on(
      'GET',
      'user',
      (_) => FakeResponse.json(
        fixture('user'),
        headers: {'x-oauth-scopes': allScopesHeader},
      ),
    )
    ..onJson('GET', statusesUrl(_repo, 42), {'values': <Object>[]})
    ..onJson('GET', statusesUrl(_repo, 40), {'values': <Object>[]})
    ..onJson('GET', pullRequestUrl(_repo, 42), fixture('pullrequest_detail'))
    ..onJson('GET', activityUrl(_repo, 42), {'values': <Object>[]})
    ..onJson('GET', commentsUrl(_repo, 42), {'values': <Object>[]})
    ..onJson('POST', pullRequestActionUrl(_repo, 42, 'approve'), {
      'approved': true,
    });
}

/// Signs in, finds the pull request in the Inbox, opens it and approves it,
/// all against the fake API. Shared by the widget test (CI) and the
/// integration test (emulator).
Future<void> loginToApprove(WidgetTester tester) async {
  final app = await AppHarness.pump(
    tester,
    serve: _serveAccountWithOnePullRequest,
  );

  await tester.enterText(find.byType(TextField).at(0), 'reviewer@example.com');
  await tester.enterText(find.byType(TextField).at(1), 'test-token-not-real');
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Add retry button to the error view'));
  await tester.pumpAndSettle();
  expect(find.byType(PullRequestScreen), findsOneWidget);

  await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
  await tester.pumpAndSettle();

  expect(
    app.adapter.countOf('POST', pullRequestActionUrl(_repo, 42, 'approve')),
    1,
  );
}
