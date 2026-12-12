import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/features/pull_requests/presentation/open_pull_requests_tab.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_row_status.dart';
import 'package:bitpocket/features/repositories/presentation/repo_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/gestures.dart';
import '../../support/meta_line_finder.dart';
import '../../support/sample_account.dart';

Future<AppHarness> _openRepositories(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
  void Function(FakeBitbucketAdapter adapter) serve = serveSampleAccount,
}) async {
  final app = await AppHarness.pump(
    tester,
    storedSession: testSession,
    preferences: preferences,
    serve: serve,
  );
  await tester.tap(find.text('Repositories').last);
  await tester.pumpAndSettle();
  return app;
}

String get _pinsKey => 'acct.${testAccount.uuid}.pins';

void main() {
  testWidgets('lists repositories grouped by workspace with one request per '
      'page', (tester) async {
    final app = await _openRepositories(tester);

    expect(find.text('Acme'), findsOneWidget);
    expect(find.text('Globex'), findsOneWidget);
    for (final name in ['API', 'Docs', 'Web App', 'Mobile']) {
      expect(find.text(name), findsOneWidget);
    }
    final repositoryListRequests = app.adapter.requests.where(
      (r) => !r.uri.path.contains('/pullrequests'),
    );
    expect(repositoryListRequests, hasLength(4));
  });

  testWidgets('pinning moves a repository to the top and persists', (
    tester,
  ) async {
    final app = await _openRepositories(tester);

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Mobile'),
        matching: find.byTooltip('Pin'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pinned'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Mobile')).dy,
      lessThan(tester.getTopLeft(find.text('Acme')).dy),
    );
    expect(app.preferences.getStringList(_pinsKey), ['globex/mobile']);
  });

  testWidgets('pins saved earlier are on top at start', (tester) async {
    await _openRepositories(
      tester,
      preferences: {
        _pinsKey: <String>['acme/docs'],
      },
    );

    expect(find.text('Pinned'), findsOneWidget);
    expect(find.byTooltip('Unpin'), findsOneWidget);
  });

  testWidgets('unpinning returns a repository to its workspace and '
      'persists', (tester) async {
    final app = await _openRepositories(
      tester,
      preferences: {
        _pinsKey: <String>['acme/docs'],
      },
    );

    await tester.tap(find.byTooltip('Unpin'));
    await tester.pumpAndSettle();

    expect(find.text('Pinned'), findsNothing);
    expect(find.text('Docs'), findsOneWidget);
    expect(app.preferences.getStringList(_pinsKey), isEmpty);
  });

  testWidgets('search filters by name and says when nothing matches', (
    tester,
  ) async {
    await _openRepositories(tester);

    await tester.enterText(find.byType(SearchBar), 'mob');
    await tester.pump();
    expect(find.text('Mobile'), findsOneWidget);
    expect(find.text('API'), findsNothing);

    await tester.enterText(find.byType(SearchBar), 'zzz');
    await tester.pump();
    expect(find.text('No repository matches "zzz".'), findsOneWidget);
  });

  testWidgets('no workspaces shows the empty state', (tester) async {
    await _openRepositories(
      tester,
      serve: (adapter) => adapter.onJson('GET', workspacesUrl, emptyPage),
    );

    expect(find.text('You have no repositories yet.'), findsOneWidget);
  });

  testWidgets('a failure shows the error and retry reloads', (tester) async {
    final app = await _openRepositories(
      tester,
      serve: (adapter) =>
          adapter.on('GET', workspacesUrl, (_) => FakeResponse.empty(503)),
    );
    expect(
      find.text('Bitbucket had a problem answering. Try again.'),
      findsOneWidget,
    );

    serveSampleAccount(app.adapter);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Mobile'), findsOneWidget);
  });

  testWidgets('without a connection it says so and offers a retry', (
    tester,
  ) async {
    await _openRepositories(
      tester,
      serve: (adapter) => adapter.on(
        'GET',
        workspacesUrl,
        (request) => throw FakeBitbucketAdapter.networkError(request),
      ),
    );

    expect(
      find.text('No connection to Bitbucket. Check your network.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
  });

  testWidgets('retry shows progress while the reload runs', (tester) async {
    final app = await _openRepositories(
      tester,
      serve: (adapter) =>
          adapter.on('GET', workspacesUrl, (_) => FakeResponse.empty(503)),
    );
    serveSampleAccount(app.adapter);
    final held = app.adapter.hold('GET', workspacesUrl);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    held.complete(FakeResponse.json(fixture('user_workspaces')));
    await tester.pumpAndSettle();
  });

  testWidgets('a pull to refresh that fails shows the error', (tester) async {
    final app = await _openRepositories(tester);
    app.adapter.on('GET', workspacesUrl, (_) => FakeResponse.empty(503));

    await pullToRefresh(tester, find.text('API'));
    await tester.pumpAndSettle();

    expect(
      find.text('Bitbucket had a problem answering. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('a workspace that fails to list is named next to the others, '
      'and retry loads it', (tester) async {
    final app = await _openRepositories(
      tester,
      serve: (adapter) {
        serveSampleAccount(adapter);
        adapter.on(
          'GET',
          repositoriesUrl('globex'),
          (_) => FakeResponse.empty(503),
        );
      },
    );
    expect(find.text('Could not load: globex'), findsOneWidget);
    expect(find.text('API'), findsOneWidget);
    expect(find.text('Mobile'), findsNothing);

    serveSampleAccount(app.adapter);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load'), findsNothing);
    expect(find.text('Mobile'), findsOneWidget);
  });

  testWidgets('pull to refresh reloads while keeping the list on screen', (
    tester,
  ) async {
    final app = await _openRepositories(tester);
    final held = app.adapter.hold('GET', workspacesUrl);

    await pullToRefresh(tester, find.text('API'));

    expect(find.text('API'), findsOneWidget);
    expect(app.adapter.countOf('GET', workspacesUrl), 2);
    held.complete(FakeResponse.json(fixture('user_workspaces')));
    await tester.pumpAndSettle();
  });

  group('repository screen', () {
    Future<AppHarness> openWebApp(
      WidgetTester tester,
      void Function(FakeBitbucketAdapter adapter) servePullRequests,
    ) async {
      final app = await _openRepositories(tester);
      servePullRequests(app.adapter);
      await tester.tap(find.text('Web App'));
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('shows four tabs, the open pull requests and the bottom bar', (
      tester,
    ) async {
      final openPullRequests = fixture('pullrequests_open');
      final app = await openWebApp(
        tester,
        (adapter) => adapter.onJson(
          'GET',
          openPullRequestsUrl('acme/web-app'),
          openPullRequests,
        ),
      );

      expect(find.byType(RepoScreen), findsOneWidget);
      expect(app.location, '/repos/acme/web-app');
      for (final tab in ['Pull requests', 'Pipelines', 'Commits', 'Branches']) {
        expect(find.widgetWithText(Tab, tab), findsOneWidget);
      }
      expect(find.byType(PullRequestTile), findsNWidgets(2));
      expect(find.text('Add retry button to the error view'), findsOneWidget);
      expect(findMetaLine(['#42', 'Ana Author', '20 h ago']), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('shows who reviewed each pull request and asks for no build '
        'status', (tester) async {
      final semantics = tester.ensureSemantics();
      final openPullRequests = fixture('pullrequests_open');
      final reviewed =
          (openPullRequests['values'] as List<dynamic>).first
              as Map<String, dynamic>;
      reviewed['participants'] = [
        {
          'user': {
            'uuid': '{bbbbbbbb-0000-4000-8000-000000000002}',
            'display_name': 'Bruno Builder',
          },
          'state': 'approved',
        },
      ];

      final app = await openWebApp(
        tester,
        (adapter) => adapter.onJson(
          'GET',
          openPullRequestsUrl('acme/web-app'),
          openPullRequests,
        ),
      );

      expect(find.byType(PullRequestTile), findsNWidgets(2));
      expect(
        find.bySemanticsLabel(RegExp('Bruno Builder: Approved')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PullRequestReviews),
          matching: find.byType(Avatar),
        ),
        findsOneWidget,
      );
      expect(
        app.adapter.requests.where((r) => r.uri.path.endsWith('/statuses')),
        isEmpty,
      );
      semantics.dispose();
    });

    testWidgets('says when there are no open pull requests', (tester) async {
      await openWebApp(
        tester,
        (adapter) => adapter.onJson(
          'GET',
          openPullRequestsUrl('acme/web-app'),
          emptyPage,
        ),
      );

      expect(find.text('No open pull requests.'), findsOneWidget);
    });

    testWidgets('shows a deleted repository as not found', (tester) async {
      await openWebApp(
        tester,
        (adapter) => adapter.on(
          'GET',
          openPullRequestsUrl('acme/web-app'),
          (_) => FakeResponse.empty(404),
        ),
      );

      expect(find.text('Not found. It may have been deleted.'), findsOneWidget);
    });
  });
}
