import 'dart:async';

import 'package:bitpocket/features/inbox/application/inbox_controller.dart';
import 'package:bitpocket/features/inbox/presentation/inbox_screen.dart';
import 'package:bitpocket/features/pull_requests/presentation/status_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/gestures.dart';
import '../../support/meta_line_finder.dart';
import '../../support/sample_account.dart';

const _successful = {
  'values': [
    {'state': 'SUCCESSFUL'},
  ],
};

Map<String, Object> _pullRequests(String repository, List<int> ids) => {
  'values': [
    for (final id in ids)
      {
        'id': id,
        'title': 'Change $id',
        'updated_on': '2026-12-0${1 + id % 4}T10:00:00.000000+00:00',
        'author': {
          'uuid': '{c0000000-0000-4000-8000-000000000000}',
          'display_name': 'Carla',
        },
        'destination': {
          'repository': {'full_name': repository},
        },
        'participants': <Object>[],
      },
  ],
};

void _serveStatuses(FakeBitbucketAdapter adapter, String repo, List<int> ids) {
  for (final id in ids) {
    adapter.onJson('GET', statusesUrl(repo, id), _successful);
  }
}

void _serveInbox(FakeBitbucketAdapter adapter) {
  serveSampleRepositories(adapter);
  serveReviewing(adapter, {
    'acme/web-app': fixture('pullrequests_reviewing'),
    'acme/api': _pullRequests('acme/api', [7]),
  });
  _serveStatuses(adapter, 'acme/web-app', [42, 40]);
  adapter.onJson('GET', statusesUrl('acme/api', 7), {
    'values': [
      {'state': 'SUCCESSFUL'},
      {'state': 'FAILED'},
    ],
  });
}

int _count(FakeBitbucketAdapter adapter, bool Function(Uri uri) where) =>
    adapter.requests.where((request) => where(request.uri)).length;

bool _isReviewingQuery(Uri uri) => uri.queryParameters.containsKey('q');
bool _isStatusQuery(Uri uri) => uri.path.endsWith('/statuses');
bool _isRepositoryList(Uri uri) => !uri.path.contains('/pullrequests');

void main() {
  testWidgets('lists pull requests waiting on the user across workspaces, '
      'newest first, within the request budget', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: _serveInbox,
    );

    final titles = tester
        .widgetList<InboxTile>(find.byType(InboxTile))
        .map((tile) => tile.pullRequest.title);
    expect(titles, [
      'Add retry button to the error view',
      'Change 7',
      'Rename the settings keys',
    ]);
    expect(findMetaLine(['acme/web-app', '#42']), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('acme/web-app #42 by Ana Author')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('You approved')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('You requested changes')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('Build passed')), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Build failed')), findsOneWidget);
    expect(_count(app.adapter, _isRepositoryList), 4);
    expect(_count(app.adapter, _isReviewingQuery), sampleRepositories.length);
    expect(_count(app.adapter, _isStatusQuery), 1);
    semantics.dispose();
  });

  testWidgets('a reviewed pull request shows who reviewed and how, the user '
      'first, and asks for no build status', (tester) async {
    final semantics = tester.ensureSemantics();
    Map<String, Object?> review(String uuid, String name, String? state) => {
      'user': {'uuid': uuid, 'display_name': name},
      'state': state,
    };
    final reviewed = _pullRequests('acme/api', [7]);
    ((reviewed['values']! as List).single as Map)['participants'] = [
      review('{r1}', 'Rui Lima', 'approved'),
      review('{r2}', 'Mia Costa', 'changes_requested'),
      review('{r3}', 'Jo Prado', null),
      review('{r4}', 'Ana Souza', 'approved'),
      review(testAccount.uuid, 'Me', 'approved'),
    ];

    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        serveSampleRepositories(adapter);
        serveReviewing(adapter, {'acme/api': reviewed});
      },
    );

    expect(
      find.bySemanticsLabel(
        RegExp(
          'You approved, Rui Lima: Approved, '
          'Mia Costa: Changes requested, Ana Souza: Approved',
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('+1'), findsOneWidget);
    expect(find.byType(BuildStatusIcon), findsNothing);
    expect(_count(app.adapter, _isStatusQuery), 0);
    semantics.dispose();
  });

  testWidgets('an account without workspaces has nothing waiting', (
    tester,
  ) async {
    await AppHarness.pump(tester, storedSession: testSession);

    expect(find.text('Nothing waits on your review.'), findsOneWidget);
    expect(find.textContaining('Could not load'), findsNothing);
  });

  testWidgets('without a connection it says so and offers a retry', (
    tester,
  ) async {
    await AppHarness.pump(
      tester,
      storedSession: testSession,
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

  testWidgets('a repository answered with the rate limit is listed as not '
      'loaded, next to what the others returned', (tester) async {
    await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        _serveInbox(adapter);
        adapter.on(
          'GET',
          reviewingUrl('globex/mobile', testAccount.uuid),
          (_) => FakeResponse.empty(429, headers: {'retry-after': '600'}),
        );
      },
    );

    expect(find.text('Could not load: globex/mobile'), findsOneWidget);
    expect(find.byType(InboxTile), findsNWidgets(3));
  });

  testWidgets('only rows on screen request their build status', (tester) async {
    final ids = [for (var id = 1; id <= 40; id++) id];
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        serveSampleRepositories(adapter);
        serveReviewing(adapter, {'acme/docs': _pullRequests('acme/docs', ids)});
        _serveStatuses(adapter, 'acme/docs', ids);
      },
    );

    final built = find.byType(InboxTile, skipOffstage: false).evaluate().length;
    expect(built, lessThan(ids.length));
    expect(_count(app.adapter, _isStatusQuery), built);
  });

  testWidgets('Mine asks each workspace once, when first selected', (
    tester,
  ) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        serveSampleAccount(adapter);
        adapter
          ..onJson(
            'GET',
            authoredUrl('acme', testAccount.uuid),
            _pullRequests('acme/web-app', [5]),
          )
          ..onJson('GET', authoredUrl('globex', testAccount.uuid), emptyPage);
        _serveStatuses(adapter, 'acme/web-app', [5]);
      },
    );
    expect(find.text('Nothing waits on your review.'), findsOneWidget);

    await tester.tap(find.text('Mine'));
    await tester.pumpAndSettle();

    expect(find.text('Change 5'), findsOneWidget);
    expect(_count(app.adapter, (uri) => uri.path.contains('/workspaces/')), 2);
    expect(_count(app.adapter, _isRepositoryList), 4);
  });

  testWidgets('a failing repository is listed with a retry that asks only it '
      'again', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        _serveInbox(adapter);
        adapter.on(
          'GET',
          reviewingUrl('globex/mobile', testAccount.uuid),
          (_) => FakeResponse.empty(503),
        );
      },
    );
    expect(find.text('Could not load: globex/mobile'), findsOneWidget);
    expect(find.byType(InboxTile), findsNWidgets(3));

    serveReviewing(app.adapter);
    _serveInbox(app.adapter);
    final before = app.adapter.requests.length;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load'), findsNothing);
    expect(app.adapter.requests.length - before, 1);
    expect(find.byType(InboxTile), findsNWidgets(3));
  });

  testWidgets('a retry tapped while other repositories still load keeps '
      'loading them', (tester) async {
    late Completer<FakeResponse> slowRepository;
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      settle: false,
      serve: (adapter) {
        _serveInbox(adapter);
        adapter.on(
          'GET',
          reviewingUrl('globex/mobile', testAccount.uuid),
          (_) => FakeResponse.empty(503),
        );
        slowRepository = adapter.hold(
          'GET',
          reviewingUrl('acme/api', testAccount.uuid),
        );
      },
    );
    expect(find.text('Could not load: globex/mobile'), findsOneWidget);
    expect(find.byType(InboxTile), findsNWidgets(2));

    serveReviewing(app.adapter);
    await tester.tap(find.text('Retry'));
    await pumpFor(tester);
    slowRepository.complete(FakeResponse.json(_pullRequests('acme/api', [7])));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load'), findsNothing);
    expect(find.text('Change 7'), findsOneWidget);
  });

  testWidgets('a workspace that fails to list is named, the other workspaces '
      'still load, and retry reloads the repository list', (tester) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        _serveInbox(adapter);
        adapter.on(
          'GET',
          repositoriesUrl('globex'),
          (_) => FakeResponse.empty(503),
        );
      },
    );
    expect(find.text('Could not load: globex'), findsOneWidget);
    expect(find.byType(InboxTile), findsNWidgets(3));

    _serveInbox(app.adapter);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load'), findsNothing);
    expect(app.adapter.countOf('GET', repositoriesUrl('globex')), 2);
  });

  testWidgets('above 50 repositories, Reviewing asks only pinned ones and '
      'says so', (tester) async {
    final names = [for (var n = 0; n < 51; n++) 'repo-$n'];
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      preferences: {
        'acct.${testAccount.uuid}.pins': <String>['acme/repo-3'],
      },
      serve: (adapter) => adapter
        ..onJson('GET', workspacesUrl, {
          'values': [
            {
              'workspace': {'slug': 'acme'},
            },
          ],
        })
        ..onJson('GET', repositoriesUrl('acme'), {
          'values': [
            for (final name in names) {'name': name, 'full_name': 'acme/$name'},
          ],
        })
        ..onJson(
          'GET',
          reviewingUrl('acme/repo-3', testAccount.uuid),
          emptyPage,
        ),
    );

    expect(_count(app.adapter, _isReviewingQuery), 1);
    expect(
      find.text(
        'You have more than 50 repositories, so Reviewing covers your pinned '
        'repositories only.',
      ),
      findsOneWidget,
    );
  });

  group('new since the last visit', () {
    String lastSeenKey() => 'acct.${testAccount.uuid}.inbox.lastSeen';

    testWidgets('counts items updated after the last visit on the badge', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = await AppHarness.pump(
        tester,
        storedSession: testSession,
        preferences: {lastSeenKey(): '2026-12-04T12:00:00.000Z'},
        serve: _serveInbox,
      );

      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Updated since your last visit')),
        findsOneWidget,
      );

      await tester.tap(find.text('Repositories'));
      await tester.pumpAndSettle();

      expect(
        app.preferences.getString(lastSeenKey()),
        '2026-12-04T15:30:00.000Z',
      );
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('1'),
        ),
        findsNothing,
      );
      semantics.dispose();
    });

    testWidgets('a pull to refresh marks the inbox as seen', (tester) async {
      final app = await AppHarness.pump(
        tester,
        storedSession: testSession,
        preferences: {lastSeenKey(): '2026-12-04T12:00:00.000Z'},
        serve: _serveInbox,
      );

      await pullToRefresh(tester, find.text('Change 7'));
      await tester.pumpAndSettle();

      expect(
        app.preferences.getString(lastSeenKey()),
        '2026-12-04T15:30:00.000Z',
      );
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('1'),
        ),
        findsNothing,
      );
    });

    testWidgets('opening a pull request marks the inbox as seen', (
      tester,
    ) async {
      final app = await AppHarness.pump(
        tester,
        storedSession: testSession,
        preferences: {lastSeenKey(): '2026-12-04T12:00:00.000Z'},
        serve: _serveInbox,
      );
      app.adapter.on(
        'GET',
        pullRequestUrl('acme/api', 7),
        (_) => FakeResponse.empty(404),
      );

      await tester.tap(find.text('Change 7'));
      await tester.pumpAndSettle();

      expect(
        app.preferences.getString(lastSeenKey()),
        '2026-12-04T15:30:00.000Z',
      );
    });

    testWidgets('switching between Reviewing and Mine marks the inbox as '
        'seen', (tester) async {
      final app = await AppHarness.pump(
        tester,
        storedSession: testSession,
        preferences: {lastSeenKey(): '2026-12-04T12:00:00.000Z'},
        serve: (adapter) {
          _serveInbox(adapter);
          adapter
            ..onJson('GET', authoredUrl('acme', testAccount.uuid), emptyPage)
            ..onJson('GET', authoredUrl('globex', testAccount.uuid), emptyPage);
        },
      );

      await tester.tap(find.text('Mine'));
      await tester.pumpAndSettle();

      expect(
        app.preferences.getString(lastSeenKey()),
        '2026-12-04T15:30:00.000Z',
      );
    });

    testWidgets('shows nothing as new on the first visit', (tester) async {
      final semantics = tester.ensureSemantics();
      await AppHarness.pump(
        tester,
        storedSession: testSession,
        serve: _serveInbox,
      );

      expect(
        find.bySemanticsLabel(RegExp('Updated since your last visit')),
        findsNothing,
      );
      semantics.dispose();
    });
  });

  testWidgets('pull to refresh keeps the list on screen while it reloads', (
    tester,
  ) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: _serveInbox,
    );
    final reload = app.adapter.hold(
      'GET',
      reviewingUrl('acme/api', testAccount.uuid),
    );

    await pullToRefresh(tester, find.text('Change 7'));

    expect(find.byType(InboxTile), findsNWidgets(3));
    expect(_count(app.adapter, (uri) => uri.path == '/2.0/user/workspaces'), 2);
    app.adapter.onJson('GET', statusesUrl('acme/api', 8), _successful);
    reload.complete(FakeResponse.json(_pullRequests('acme/api', [7, 8])));
    await tester.pumpAndSettle();
    expect(find.byType(InboxTile), findsNWidgets(4));
  });

  testWidgets('signed out, a refresh settles without touching the inbox', (
    tester,
  ) async {
    final app = await AppHarness.pump(tester);
    final before = app.container.read(inboxControllerProvider);

    await app.container.read(inboxControllerProvider.notifier).refresh();

    expect(app.container.read(inboxControllerProvider), same(before));
  });

  testWidgets('a load superseded by a newer one still completes', (
    tester,
  ) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: _serveInbox,
    );
    final controller = app.container.read(inboxControllerProvider.notifier);
    final held = app.adapter.hold(
      'GET',
      reviewingUrl('acme/api', testAccount.uuid),
    );
    var firstFinished = false;

    unawaited(controller.refresh().then((_) => firstFinished = true));
    await tester.pump();
    unawaited(controller.refresh());
    await tester.pumpAndSettle();

    expect(firstFinished, isTrue);
    held.complete(FakeResponse.json(_pullRequests('acme/api', [7])));
    await tester.pumpAndSettle();
  });

  testWidgets('a row scrolled away and back does not ask for its build '
      'status again; a refresh does', (tester) async {
    final ids = [for (var id = 1; id <= 40; id++) id];
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        serveSampleRepositories(adapter);
        serveReviewing(adapter, {'acme/docs': _pullRequests('acme/docs', ids)});
        _serveStatuses(adapter, 'acme/docs', ids);
      },
    );
    final list = find.byType(Scrollable).last;
    final newest = find.text(
      tester.widget<InboxTile>(find.byType(InboxTile).first).pullRequest.title,
    );
    final oldest = find.text('Change 40');

    await tester.scrollUntilVisible(oldest, 500, scrollable: list);
    await tester.pumpAndSettle();
    expect(newest, findsNothing);
    await tester.scrollUntilVisible(newest, -500, scrollable: list);
    await tester.pumpAndSettle();

    final asked = _count(app.adapter, _isStatusQuery);
    final perPullRequest = <String, int>{};
    for (final request in app.adapter.requests) {
      if (_isStatusQuery(request.uri)) {
        perPullRequest.update(
          request.uri.path,
          (n) => n + 1,
          ifAbsent: () => 1,
        );
      }
    }
    expect(perPullRequest.values, everyElement(1));

    unawaited(app.container.read(inboxControllerProvider.notifier).refresh());
    await tester.pumpAndSettle();
    expect(_count(app.adapter, _isStatusQuery), greaterThan(asked));
  });
}
