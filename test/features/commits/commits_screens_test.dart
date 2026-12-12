import 'dart:io';

import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/commits/presentation/commit_screen.dart';
import 'package:bitpocket/features/commits/presentation/commits_tab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/meta_line_finder.dart';
import '../../support/sample_account.dart';
import 'commit_payloads.dart';

const _repo = 'acme/api';
const _api = RepositoryRef(workspace: 'acme', slug: 'api');
const _secondPage =
    'https://api.bitbucket.org/2.0/repositories/$_repo/commits?page=2';

Future<AppHarness> _pump(
  WidgetTester tester,
  void Function(FakeBitbucketAdapter adapter) serve,
) => AppHarness.pump(
  tester,
  storedSession: testSession,
  serve: (adapter) {
    serveSampleAccount(adapter);
    serve(adapter);
  },
);

Map<String, Object?> _firstPage({bool more = true}) => {
  'values': [
    for (var number = 40; number > 0; number--)
      commitJson(number, message: 'Commit $number'),
  ],
  if (more) 'next': _secondPage,
};

Future<void> _scrollDownTo(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    500,
    scrollable: find
        .ancestor(
          of: find.byType(CommitTile).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  group('commits tab', () {
    testWidgets('lists the history and loads the next part only when the '
        'end is reached', (tester) async {
      final app = await _pump(
        tester,
        (adapter) => adapter
          ..onJson('GET', commitsUrl(_repo), _firstPage())
          ..onJson('GET', _secondPage, {
            'values': [commitJson(900, message: 'The oldest commit')],
          }),
      );

      await app.go(const RepoRoute(_api, tab: RepoTab.commits).location);

      expect(find.text('Commit 40'), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(CommitTile, 'Commit 40'),
          matching: findMetaLine(['Ana Author', '4 d ago', 'aaaaaaa']),
        ),
        findsOneWidget,
      );
      expect(app.adapter.countOf('GET', _secondPage), 0);

      await _scrollDownTo(tester, 'The oldest commit');

      expect(find.text('The oldest commit'), findsOneWidget);
      expect(app.adapter.countOf('GET', _secondPage), 1);
    });

    testWidgets('a next part that fails keeps the list and offers a retry', (
      tester,
    ) async {
      final app = await _pump(
        tester,
        (adapter) => adapter
          ..onJson('GET', commitsUrl(_repo), _firstPage())
          ..on('GET', _secondPage, (_) => FakeResponse.empty(503)),
      );
      await app.go(const RepoRoute(_api, tab: RepoTab.commits).location);

      await _scrollDownTo(
        tester,
        'Bitbucket had a problem answering. Try again.',
      );

      expect(find.text('Commit 1'), findsOneWidget);
      expect(app.adapter.countOf('GET', _secondPage), 1);

      app.adapter.onJson('GET', _secondPage, {
        'values': [commitJson(900, message: 'The oldest commit')],
      });
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      await _scrollDownTo(tester, 'The oldest commit');
    });

    testWidgets('says when there are no commits', (tester) async {
      final app = await _pump(
        tester,
        (adapter) => adapter.onJson('GET', commitsUrl(_repo), emptyPage),
      );

      await app.go(const RepoRoute(_api, tab: RepoTab.commits).location);

      expect(find.text('No commits.'), findsOneWidget);
    });
  });

  group('branches tab', () {
    void serveBranches(FakeBitbucketAdapter adapter) => adapter
      ..onJson('GET', branchesUrl(_repo), {
        'values': [branchJson('main'), branchJson('feature/login')],
      })
      ..onJson('GET', branchesUrl(_repo, query: 'log'), {
        'values': [branchJson('feature/login')],
      })
      ..onJson('GET', branchesUrl(_repo, query: 'zzz'), emptyPage);

    Future<void> search(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(SearchBar), text);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    testWidgets('lists branches and searches once typing pauses, with one '
        'request per search', (tester) async {
      final app = await _pump(tester, serveBranches);
      await app.go(const RepoRoute(_api, tab: RepoTab.branches).location);
      expect(find.text('main'), findsOneWidget);
      expect(find.text('feature/login'), findsOneWidget);

      await tester.enterText(find.byType(SearchBar), 'lo');
      await tester.pump(const Duration(milliseconds: 100));
      await search(tester, 'log');

      expect(find.text('main'), findsNothing);
      expect(find.text('feature/login'), findsOneWidget);
      expect(app.adapter.countOf('GET', branchesUrl(_repo, query: 'log')), 1);

      await search(tester, 'zzz');
      expect(find.text('No branch matches "zzz".'), findsOneWidget);
    });

    testWidgets('choosing a branch shows its history in the Commits tab, and '
        'the chip goes back to every branch', (tester) async {
      final app = await _pump(tester, (adapter) {
        serveBranches(adapter);
        adapter
          ..onJson('GET', commitsUrl(_repo, branch: 'feature/login'), {
            'values': [commitJson(3, message: 'Add the login form')],
          })
          ..onJson('GET', commitsUrl(_repo), {
            'values': [commitJson(9, message: 'Release 1.0')],
          });
      });
      await app.go(const RepoRoute(_api, tab: RepoTab.branches).location);

      await tester.tap(find.text('feature/login'));
      await tester.pumpAndSettle();

      expect(find.text('Branch: feature/login'), findsOneWidget);
      expect(find.text('Add the login form'), findsOneWidget);

      await tester.tap(find.byTooltip('Show all branches'));
      await tester.pumpAndSettle();

      expect(find.text('Branch: feature/login'), findsNothing);
      expect(find.text('Release 1.0'), findsOneWidget);
    });
  });

  group('commit', () {
    final hash = commitHash(7);

    void serveCommit(FakeBitbucketAdapter adapter) => adapter
      ..onJson(
        'GET',
        commitUrl(_repo, hash),
        commitJson(7, message: 'Register the routes\n\nNeeded by the shell.'),
      )
      ..onJson(
        'GET',
        commitDiffstatUrl(_repo, hash),
        fixture('pullrequest_diffstat'),
      )
      ..on(
        'GET',
        commitFileDiffUrl(_repo, hash, 'lib/app.dart'),
        (_) => FakeResponse.text(
          File('test/fixtures/app_dart.diff').readAsStringSync(),
        ),
      );

    testWidgets('opens from the history, full height, with its message and '
        'changed files', (tester) async {
      final app = await _pump(tester, (adapter) {
        serveCommit(adapter);
        adapter.onJson('GET', commitsUrl(_repo), {
          'values': [commitJson(7, message: 'Register the routes')],
        });
      });
      await app.go(const RepoRoute(_api, tab: RepoTab.commits).location);

      await tester.tap(find.text('Register the routes'));
      await tester.pumpAndSettle();

      expect(find.byType(CommitScreen), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Commit aaaaaaa'), findsOneWidget);
      expect(find.textContaining('Needed by the shell.'), findsOneWidget);
      expect(find.text('lib/app.dart'), findsOneWidget);
      expect(
        app.adapter.requests.where((r) => r.uri.path.contains('/diff/')),
        isEmpty,
      );
    });

    testWidgets('a file expands to its diff, which is read-only', (
      tester,
    ) async {
      final app = await _pump(tester, serveCommit);
      await app.go(CommitRoute(_api, hash).location);

      await tester.tap(find.text('lib/app.dart'));
      await tester.pumpAndSettle();
      final line = find.text("import 'd.dart';", findRichText: true);
      expect(line, findsOneWidget);

      await tester.longPress(line);
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsNothing);
      expect(app.adapter.countOf('GET', commentsUrl(_repo, 0)), 0);
    });

    testWidgets('a file too large to show says so', (tester) async {
      final app = await _pump(tester, serveCommit);
      await app.go(CommitRoute(_api, hash).location);

      await tester.tap(find.text('lib/generated.g.dart'));
      await tester.pumpAndSettle();

      expect(find.text('This file is too large to show here.'), findsOneWidget);
      expect(app.links.opened, isEmpty);
    });

    testWidgets('changed files that fail to load can be retried', (
      tester,
    ) async {
      final app = await _pump(tester, (adapter) {
        serveCommit(adapter);
        adapter.on(
          'GET',
          commitDiffstatUrl(_repo, hash),
          (_) => FakeResponse.empty(503),
        );
      });
      await app.go(CommitRoute(_api, hash).location);
      expect(find.textContaining('Needed by the shell.'), findsOneWidget);
      expect(find.text('lib/app.dart'), findsNothing);

      serveCommit(app.adapter);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('lib/app.dart'), findsOneWidget);
    });
  });
}
