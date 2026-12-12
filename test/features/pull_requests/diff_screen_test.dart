import 'dart:io';

import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/pull_requests/presentation/diff_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/meta_line_finder.dart';
import '../../support/sample_account.dart';

void _serve(FakeBitbucketAdapter adapter) {
  serveSampleAccount(adapter);
  final detail = fixture('pullrequest_detail');
  adapter
    ..onJson('GET', pullRequestUrl(webAppFullName, 42), detail)
    ..onJson('GET', activityUrl(webAppFullName, 42), emptyPage)
    ..onJson('GET', buildChecksUrl(webAppFullName, 42), emptyPage)
    ..onJson(
      'GET',
      diffstatUrl(webAppFullName, 42),
      fixture('pullrequest_diffstat'),
    )
    ..onJson(
      'GET',
      commentsUrl(webAppFullName, 42),
      fixture('pullrequest_comments'),
    )
    ..on(
      'GET',
      fileDiffUrl(webAppFullName, 42, 'lib/app.dart'),
      (_) => FakeResponse.text(
        File('test/fixtures/app_dart.diff').readAsStringSync(),
      ),
    )
    ..on(
      'GET',
      fileDiffUrl(webAppFullName, 42, 'assets/logo.png'),
      (_) => FakeResponse.text(
        'diff --git a/assets/logo.png b/assets/logo.png\n'
        'Binary files /dev/null and b/assets/logo.png differ\n',
      ),
    );
}

bool _isFileDiff(Uri uri) => uri.path.endsWith('/diff');

Future<AppHarness> _openDiff(
  WidgetTester tester, {
  void Function(FakeBitbucketAdapter adapter) serve = _serve,
  Map<String, Object> preferences = const {},
}) async {
  final app = await AppHarness.pump(
    tester,
    storedSession: testSession,
    serve: serve,
    preferences: preferences,
  );
  await app.go(const PullRequestRoute(webApp, 42).location);
  await tester.tap(find.text('Files changed'));
  await tester.pumpAndSettle();
  return app;
}

Future<void> _expand(WidgetTester tester, String path) async {
  await tester.tap(find.text(path));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opening the pull request and its file list fetches no file '
      'diff', (tester) async {
    final app = await _openDiff(tester);

    expect(find.byType(DiffScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('lib/app.dart'), findsOneWidget);
    expect(findMetaLine(['Modified', '+3', '\u22122']), findsOneWidget);
    expect(app.adapter.requests.where((r) => _isFileDiff(r.uri)), isEmpty);
  });

  testWidgets('expanding a file fetches only its diff, with threads at their '
      'lines and outdated ones on top', (tester) async {
    final app = await _openDiff(tester);

    await _expand(tester, 'lib/app.dart');

    expect(app.adapter.requests.where((r) => _isFileDiff(r.uri)), hasLength(1));
    expect(find.text("import 'd.dart';", findRichText: true), findsOneWidget);
    expect(find.text('Why import d.dart here?'), findsOneWidget);
    expect(find.text('It registers the routes.'), findsOneWidget);
    expect(find.text('On an earlier revision'), findsOneWidget);
    expect(find.text('Looks good overall.'), findsNothing);
    expect(find.text('removed'), findsNothing);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Typo in the old version.'), lessThan(top("import 'a.dart';")));
    expect(
      top('Why import d.dart here?'),
      greaterThan(top("import 'd.dart';")),
    );
    expect(top('Why import d.dart here?'), lessThan(top('void main() {}')));
  });

  testWidgets('comments that fail to load are reported with a retry, and the '
      'diff still shows', (tester) async {
    final app = await _openDiff(
      tester,
      serve: (adapter) {
        _serve(adapter);
        adapter.on(
          'GET',
          commentsUrl(webAppFullName, 42),
          (_) => FakeResponse.empty(503),
        );
      },
    );
    await _expand(tester, 'lib/app.dart');
    expect(find.text('Could not load the comments.'), findsOneWidget);
    expect(find.text("import 'd.dart';", findRichText: true), findsOneWidget);

    _serve(app.adapter);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Could not load the comments.'), findsNothing);
    expect(find.text('Why import d.dart here?'), findsOneWidget);
  });

  testWidgets("a file's header stays on top while its diff scrolls", (
    tester,
  ) async {
    final longDiff = [
      '@@ -0,0 +1,300 @@',
      for (var line = 1; line <= 300; line++) '+line $line',
    ].join('\n');
    await _openDiff(
      tester,
      serve: (adapter) {
        _serve(adapter);
        adapter.on(
          'GET',
          fileDiffUrl(webAppFullName, 42, 'lib/app.dart'),
          (_) => FakeResponse.text(longDiff),
        );
      },
    );
    await _expand(tester, 'lib/app.dart');
    final list = find.byType(CustomScrollView);

    await tester.drag(list, const Offset(0, -1500));
    await tester.pumpAndSettle();

    expect(find.text('line 1', findRichText: true), findsNothing);
    expect(
      tester.getTopLeft(find.widgetWithText(ListTile, 'lib/app.dart')).dy,
      tester.getTopLeft(list).dy,
    );
  });

  testWidgets('expand all opens every file at once, and collapse all closes '
      'them', (tester) async {
    final app = await _openDiff(
      tester,
      serve: (adapter) {
        _serve(adapter);
        adapter.on(
          'GET',
          fileDiffUrl(webAppFullName, 42, 'lib/new_name.dart'),
          (_) => FakeResponse.text('@@ -1 +1 @@\n-old\n+renamed'),
        );
      },
    );

    await tester.tap(find.byTooltip('Expand all'));
    await tester.pumpAndSettle();

    expect(find.text("import 'c.dart';", findRichText: true), findsOneWidget);
    expect(app.adapter.requests.where((r) => _isFileDiff(r.uri)), hasLength(3));

    await tester.tap(find.byTooltip('Collapse all'));
    await tester.pumpAndSettle();

    expect(find.text("import 'c.dart';", findRichText: true), findsNothing);
    expect(find.byTooltip('Expand all'), findsOneWidget);
  });

  testWidgets('next file brings the following file to the top', (tester) async {
    String longDiff(String word) => [
      '@@ -0,0 +1,300 @@',
      for (var line = 1; line <= 300; line++) '+$word $line',
    ].join('\n');
    await _openDiff(
      tester,
      serve: (adapter) {
        _serve(adapter);
        adapter
          ..on(
            'GET',
            fileDiffUrl(webAppFullName, 42, 'lib/app.dart'),
            (_) => FakeResponse.text(longDiff('first')),
          )
          ..on(
            'GET',
            fileDiffUrl(webAppFullName, 42, 'assets/logo.png'),
            (_) => FakeResponse.text(longDiff('second')),
          )
          ..on(
            'GET',
            fileDiffUrl(webAppFullName, 42, 'lib/new_name.dart'),
            (_) => FakeResponse.text(longDiff('third')),
          );
      },
    );
    await tester.tap(find.byTooltip('Expand all'));
    await tester.pumpAndSettle();
    final list = find.byType(CustomScrollView);
    double topOf(String path) =>
        tester.getTopLeft(find.widgetWithText(ListTile, path)).dy;

    await tester.tap(find.byTooltip('Next file'));
    await tester.pumpAndSettle();

    expect(topOf('assets/logo.png'), tester.getTopLeft(list).dy);
    expect(find.text('second 1', findRichText: true), findsOneWidget);

    await tester.tap(find.byTooltip('Next file'));
    await tester.pumpAndSettle();

    expect(find.text('third 1', findRichText: true), findsOneWidget);
    expect(find.text('second 1', findRichText: true), findsNothing);
  });

  group('indentation', () {
    const flush = 'void main() {';
    final long = [for (var word = 1; word <= 40; word++) 'word$word'].join(' ');

    Future<void> openLines(WidgetTester tester, List<String> lines) async {
      await _openDiff(
        tester,
        serve: (adapter) {
          _serve(adapter);
          adapter.on(
            'GET',
            fileDiffUrl(webAppFullName, 42, 'lib/app.dart'),
            (_) => FakeResponse.text(
              [
                '@@ -0,0 +1,${lines.length} @@',
                for (final line in lines) '+$line',
              ].join('\n'),
            ),
          );
        },
      );
      await _expand(tester, 'lib/app.dart');
    }

    Rect codeOf(WidgetTester tester, String text) =>
        tester.getRect(find.text(text, findRichText: true));

    for (final (name, indent) in [('spaces', '    '), ('a tab', '\t')]) {
      testWidgets('a long line indented with $name wraps under its own '
          'indentation', (tester) async {
        await openLines(tester, [flush, '$indent$long']);

        final unindented = codeOf(tester, flush);
        final wrapped = codeOf(tester, long);

        expect(wrapped.height, greaterThan(unindented.height));
        expect(wrapped.left, greaterThan(unindented.left));
      });
    }

    testWidgets('a tab indents as far as four spaces', (tester) async {
      await openLines(tester, [flush, '    spaces();', '\ttab();']);

      expect(codeOf(tester, 'tab();').left, codeOf(tester, 'spaces();').left);
    });
  });

  testWidgets('says when the pull request changed no files', (tester) async {
    await _openDiff(
      tester,
      serve: (adapter) {
        _serve(adapter);
        adapter.onJson('GET', diffstatUrl(webAppFullName, 42), emptyPage);
      },
    );

    expect(find.text('No changed files.'), findsOneWidget);
    expect(find.byTooltip('Next file'), findsNothing);
  });

  testWidgets('a file above the threshold is not fetched and says so', (
    tester,
  ) async {
    final app = await _openDiff(tester);

    await _expand(tester, 'lib/generated.g.dart');

    expect(find.text('This file is too large to show here.'), findsOneWidget);
    expect(app.adapter.requests.where((r) => _isFileDiff(r.uri)), isEmpty);
    expect(app.links.opened, isEmpty);
  });

  testWidgets('a binary file is marked and a rename shows both paths', (
    tester,
  ) async {
    await _openDiff(tester);

    expect(find.text('lib/old_name.dart → lib/new_name.dart'), findsOneWidget);
    await _expand(tester, 'assets/logo.png');

    expect(find.text('Binary file'), findsOneWidget);
  });

  testWidgets('a removed file is listed by its old path and shows the lines '
      'it lost', (tester) async {
    await _openDiff(
      tester,
      serve: (adapter) {
        _serve(adapter);
        adapter
          ..onJson('GET', diffstatUrl(webAppFullName, 42), {
            'values': [
              {
                'status': 'removed',
                'lines_added': 0,
                'lines_removed': 2,
                'old': {'path': 'lib/gone.dart'},
                'new': null,
              },
            ],
          })
          ..on(
            'GET',
            fileDiffUrl(webAppFullName, 42, 'lib/gone.dart'),
            (_) => FakeResponse.text(
              'diff --git a/lib/gone.dart b/lib/gone.dart\n'
              'deleted file mode 100644\n'
              '--- a/lib/gone.dart\n'
              '+++ /dev/null\n'
              '@@ -1,2 +0,0 @@\n'
              '-void gone() {}\n'
              '-// Nothing calls this.\n',
            ),
          );
      },
    );
    expect(findMetaLine(['Removed', '+0', '\u22122']), findsOneWidget);

    await _expand(tester, 'lib/gone.dart');

    expect(find.text('void gone() {}', findRichText: true), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('diff view golden, ${brightness.name}', tags: 'golden', (
      tester,
    ) async {
      await _openDiff(tester, preferences: {'app.theme': brightness.name});
      await _expand(tester, 'lib/app.dart');

      await expectLater(
        find.byType(DiffScreen),
        matchesGoldenFile('goldens/diff_${brightness.name}.png'),
      );
    });
  }
}
