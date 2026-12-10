import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/auth/presentation/login_screen.dart';
import 'package:bitpocket/features/inbox/presentation/inbox_screen.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_screen.dart';
import 'package:bitpocket/features/repositories/presentation/repo_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/bitbucket_routes.dart';
import '../support/fake_bitbucket_adapter.dart';
import '../support/fixtures.dart';
import '../support/sample_account.dart';

const _repo = 'acme/web-app';
const _pullRequestLink = 'https://bitbucket.org/acme/web-app/pull-requests/42';

void _serve(FakeBitbucketAdapter adapter) {
  serveSampleAccount(adapter);
  adapter
    ..onJson('GET', pullRequestUrl(_repo, 42), fixture('pullrequest_detail'))
    ..onJson('GET', activityUrl(_repo, 42), {'values': <Object>[]})
    ..onJson('GET', commentsUrl(_repo, 42), {'values': <Object>[]})
    ..onJson('GET', diffstatUrl(_repo, 42), {'values': <Object>[]})
    ..onJson('GET', buildChecksUrl(_repo, 42), {'values': <Object>[]})
    ..onJson('GET', openPullRequestsUrl(_repo), {'values': <Object>[]});
}

Future<void> _openWithBitPocket(WidgetTester tester, String link) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': link}),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a pull request link lands on that pull request', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: _serve,
    );

    await _openWithBitPocket(tester, _pullRequestLink);

    expect(find.byType(PullRequestScreen), findsOneWidget);
    expect(app.location, '/repos/acme/web-app/pull-requests/42');
    expect(app.adapter.countOf('GET', pullRequestUrl(_repo, 42)), 1);
  });

  testWidgets('a screen opened by a link still has a way back, to its '
      'parent', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: _serve,
    );
    await _openWithBitPocket(tester, _pullRequestLink);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(InboxScreen), findsOneWidget);
    expect(app.location, InboxRoute.path);
  });

  testWidgets('a repository link lands on its screen', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: _serve,
    );

    await _openWithBitPocket(tester, 'https://bitbucket.org/acme/web-app');

    expect(find.byType(RepoScreen), findsOneWidget);
    expect(
      app.location,
      const RepoRoute(RepositoryRef(workspace: 'acme', slug: 'web-app'))
          .location,
    );
  });

  testWidgets('a link the app has no screen for opens in the browser and '
      'the app stays usable', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: _serve,
    );
    const link = 'https://bitbucket.org/acme/web-app/src/main/README.md';

    await _openWithBitPocket(tester, link);

    expect(app.links.opened, [Uri.parse(link)]);
    expect(find.byType(InboxScreen), findsOneWidget);
  });

  for (final location in [
    '/repos/acme/web-app/pull-requests/not-a-number',
    '/repos/acme/web-app/pull-requests/not-a-number/diff',
  ]) {
    testWidgets('$location has no pull request to show and opens the Inbox', (
      tester,
    ) async {
      final app = await AppHarness.pump(
        tester,
        storedSession: testSession,
        serve: _serve,
      );

      await app.go(location);

      expect(tester.takeException(), isNull);
      expect(app.location, InboxRoute.path);
      expect(find.byType(InboxScreen), findsOneWidget);
    });
  }

  testWidgets('signed out, a link asks to sign in and keeps its target', (
    tester,
  ) async {
    final app = await AppHarness.pump(tester, serve: _serve);

    await _openWithBitPocket(tester, _pullRequestLink);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      Uri.parse(app.location).queryParameters[returnLocationParameter],
      '/repos/acme/web-app/pull-requests/42',
    );
  });
}
