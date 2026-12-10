import 'package:bitpocket/features/pull_requests/presentation/pull_request_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_harness.dart';
import 'bitbucket_routes.dart';
import 'fake_bitbucket_adapter.dart';
import 'fixtures.dart';
import 'sample_account.dart';
import 'session_steps.dart';

void _serveAccountWithOnePullRequest(FakeBitbucketAdapter adapter) {
  serveSampleRepositories(adapter);
  serveReviewing(adapter, {webAppFullName: fixture('pullrequests_reviewing')});
  serveSignedInUser(adapter);
  adapter
    ..onJson('GET', buildChecksUrl(webAppFullName, 42), emptyPage)
    ..onJson('GET', statusesUrl(webAppFullName, 40), emptyPage)
    ..onJson(
      'GET',
      pullRequestUrl(webAppFullName, 42),
      fixture('pullrequest_detail'),
    )
    ..onJson('GET', activityUrl(webAppFullName, 42), emptyPage)
    ..onJson('GET', commentsUrl(webAppFullName, 42), emptyPage)
    ..onJson('GET', diffstatUrl(webAppFullName, 42), emptyPage)
    ..onJson('POST', pullRequestActionUrl(webAppFullName, 42, 'approve'), {
      'approved': true,
    });
}

Future<void> loginToApprove(WidgetTester tester) async {
  final app = await AppHarness.pump(
    tester,
    serve: _serveAccountWithOnePullRequest,
  );

  await signIn(tester);

  await tester.tap(find.text('Add retry button to the error view'));
  await tester.pumpAndSettle();
  expect(find.byType(PullRequestScreen), findsOneWidget);

  await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
  await tester.pumpAndSettle();

  expect(
    app.adapter.countOf(
      'POST',
      pullRequestActionUrl(webAppFullName, 42, 'approve'),
    ),
    1,
  );
}
