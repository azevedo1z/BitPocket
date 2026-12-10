import 'dart:convert';
import 'dart:io';

import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/bitbucket_routes.dart';
import '../../support/fake_bitbucket_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/sample_account.dart';

final String _commentsPost = pullRequestActionUrl(
  webAppFullName,
  42,
  'comments',
);

void _serve(FakeBitbucketAdapter adapter) {
  serveSampleAccount(adapter);
  adapter
    ..onJson(
      'GET',
      pullRequestUrl(webAppFullName, 42),
      fixture('pullrequest_detail'),
    )
    ..onJson('GET', activityUrl(webAppFullName, 42), emptyPage)
    ..onJson('GET', buildChecksUrl(webAppFullName, 42), emptyPage)
    ..onJson(
      'GET',
      commentsUrl(webAppFullName, 42),
      fixture('pullrequest_comments'),
    )
    ..onJson(
      'GET',
      diffstatUrl(webAppFullName, 42),
      fixture('pullrequest_diffstat'),
    )
    ..on(
      'GET',
      fileDiffUrl(webAppFullName, 42, 'lib/app.dart'),
      (_) => FakeResponse.text(
        File('test/fixtures/app_dart.diff').readAsStringSync(),
      ),
    )
    ..onJson('POST', _commentsPost, {'id': 500});
}

Object? _sentBody(FakeBitbucketAdapter adapter, String method, String url) =>
    jsonDecode(
      jsonEncode(
        adapter.requests
            .singleWhere(
              (r) =>
                  r.method == method &&
                  r.uri.path ==
                      Uri.parse('https://api.bitbucket.org/2.0/$url').path,
            )
            .data,
      ),
    );

Future<AppHarness> _openPullRequest(WidgetTester tester) async {
  final app = await AppHarness.pump(
    tester,
    storedSession: testSession,
    serve: _serve,
  );
  await app.go(const PullRequestRoute(webApp, 42).location);
  return app;
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<AppHarness> _openFile(WidgetTester tester) async {
  final app = await _openPullRequest(tester);
  await tester.tap(find.byTooltip('View changes'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('lib/app.dart'));
  await tester.pumpAndSettle();
  return app;
}

Future<void> _write(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).last, text);
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Send'));
  await tester.pumpAndSettle();
}

void main() {
  test('anchorFor points added and context lines at the new file and '
      'removed lines at the old file', () {
    const path = 'lib/app.dart';

    final added = anchorFor(
      path,
      const DiffLine(DiffLineKind.added, 'x', newLine: 3),
    );
    final context = anchorFor(
      path,
      const DiffLine(DiffLineKind.context, 'x', oldLine: 4, newLine: 5),
    );
    final removed = anchorFor(
      path,
      const DiffLine(DiffLineKind.removed, 'x', oldLine: 2),
    );

    expect((added.to, added.from), (3, null));
    expect((context.to, context.from), (5, null));
    expect((removed.to, removed.from), (null, 2));
  });

  group('placeThreads', () {
    const added = DiffLine(DiffLineKind.added, 'new', newLine: 3);
    const removed = DiffLine(DiffLineKind.removed, 'old', oldLine: 3);
    const context = DiffLine(
      DiffLineKind.context,
      'same',
      oldLine: 4,
      newLine: 4,
    );
    const hunks = [
      DiffHunk('@@ -3,2 +3,2 @@', [removed, added, context]),
    ];

    CommentThread thread(int id, {int? from, int? to, bool outdated = false}) =>
        CommentThread(
          PullRequestComment(
            id: id,
            author: 'Ana',
            createdOn: DateTime.utc(2026, 12),
            text: 'Comment $id',
            isDeleted: false,
            isResolved: false,
            inline: InlineAnchor(path: 'lib/app.dart', from: from, to: to),
          ),
          const [],
          isOutdated: outdated,
        );

    test('a new-file anchor goes on the added line, an old-file anchor on '
        'the removed line with the same number', () {
      final onNew = thread(1, to: 3);
      final onOld = thread(2, from: 3);

      final placement = placeThreads([onNew, onOld], hunks);

      expect(placement.byLine[added], [onNew]);
      expect(placement.byLine[removed], [onOld]);
      expect(placement.unplaced, isEmpty);
    });

    test('a context line takes anchors by its old and its new number', () {
      final onNew = thread(1, to: 4);
      final onOld = thread(2, from: 4);

      final placement = placeThreads([onNew, onOld], hunks);

      expect(placement.byLine[context], [onNew, onOld]);
    });

    test('an earlier revision, or a line outside the hunks, is unplaced', () {
      final outdated = thread(1, to: 3, outdated: true);
      final outside = thread(2, to: 90);

      final placement = placeThreads([outdated, outside], hunks);

      expect(placement.byLine, isEmpty);
      expect(placement.unplaced, [outdated, outside]);
    });

    test(
      'inlineThreadsByPath groups inline threads and drops general ones',
      () {
        final inline = thread(1, to: 3);
        final general = CommentThread(
          PullRequestComment(
            id: 2,
            author: 'Ana',
            createdOn: DateTime.utc(2026, 12),
            text: 'General',
            isDeleted: false,
            isResolved: false,
          ),
          const [],
          isOutdated: false,
        );

        expect(inlineThreadsByPath([inline, general]), {
          'lib/app.dart': [inline],
        });
      },
    );
  });

  testWidgets('a pull request comment is sent once, then the comments reload', (
    tester,
  ) async {
    final app = await _openPullRequest(tester);
    await _scrollTo(tester, find.text('Looks good overall.'));

    await tester.tap(find.byTooltip('Comment'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Send'))
          .onPressed,
      isNull,
    );
    await _write(tester, '  Ship it.  ');

    expect(_sentBody(app.adapter, 'POST', _commentsPost), {
      'content': {'raw': 'Ship it.'},
    });
    expect(app.adapter.countOf('GET', commentsUrl(webAppFullName, 42)), 2);
  });

  testWidgets('a comment that fails to send is reported and the comments '
      'are not reloaded', (tester) async {
    final app = await _openPullRequest(tester);
    app.adapter.on('POST', _commentsPost, (_) => FakeResponse.empty(503));

    await tester.tap(find.byTooltip('Comment'));
    await tester.pumpAndSettle();
    await _write(tester, 'Ship it.');

    expect(
      find.text('Bitbucket had a problem answering. Try again.'),
      findsOneWidget,
    );
    expect(app.adapter.countOf('GET', commentsUrl(webAppFullName, 42)), 1);
  });

  testWidgets('a reply to a pull request comment names its parent', (
    tester,
  ) async {
    final app = await _openPullRequest(tester);
    await _scrollTo(tester, find.text('Reply'));

    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    expect(find.text('Reply to Bruno Builder'), findsOneWidget);
    await _write(tester, 'Thanks!');

    expect(_sentBody(app.adapter, 'POST', _commentsPost), {
      'content': {'raw': 'Thanks!'},
      'parent': {'id': 80},
    });
  });

  for (final (line, anchor) in [
    ("import 'd.dart';", {'path': 'lib/app.dart', 'to': 3}),
    ("import 'b.dart';", {'path': 'lib/app.dart', 'from': 2}),
    ('void main() {}', {'path': 'lib/app.dart', 'to': 5}),
  ]) {
    testWidgets('a long press on the line "$line" comments on it', (
      tester,
    ) async {
      final app = await _openFile(tester);

      await tester.longPress(find.text(line, findRichText: true));
      await tester.pumpAndSettle();
      expect(
        find.text('Comment on lib/app.dart:${anchor['to'] ?? anchor['from']}'),
        findsOneWidget,
      );
      await _write(tester, 'Nit.');

      expect(_sentBody(app.adapter, 'POST', _commentsPost), {
        'content': {'raw': 'Nit.'},
        'inline': anchor,
      });
    });
  }

  testWidgets('a tap on a line, as when scrolling, opens no composer', (
    tester,
  ) async {
    await _openFile(tester);

    await tester.tap(find.text("import 'd.dart';", findRichText: true));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('an inline thread can be answered and resolved', (tester) async {
    final app = await _openFile(tester);
    final resolveUrl = pullRequestActionUrl(
      webAppFullName,
      42,
      'comments/101/resolve',
    );
    app.adapter.onJson('POST', resolveUrl, <String, Object>{});
    final thread = find.ancestor(
      of: find.text('Why import d.dart here?'),
      matching: find.byType(Card),
    );

    await tester.tap(
      find.descendant(of: thread, matching: find.text('Resolve')),
    );
    await tester.pumpAndSettle();
    expect(app.adapter.countOf('POST', resolveUrl), 1);

    await tester.tap(find.descendant(of: thread, matching: find.text('Reply')));
    await tester.pumpAndSettle();
    await _write(tester, 'Agreed.');
    expect(_sentBody(app.adapter, 'POST', _commentsPost), {
      'content': {'raw': 'Agreed.'},
      'parent': {'id': 101},
    });
  });

  testWidgets('a resolved thread offers Unresolve, which sends a DELETE', (
    tester,
  ) async {
    final app = await AppHarness.pump(
      tester,
      storedSession: testSession,
      serve: (adapter) {
        _serve(adapter);
        final comments = fixture('pullrequest_comments');
        ((comments['values'] as List).first as Map)['resolution'] = {
          'type': 'comment_resolution',
        };
        adapter.onJson('GET', commentsUrl(webAppFullName, 42), comments);
      },
    );
    final unresolveUrl = pullRequestActionUrl(
      webAppFullName,
      42,
      'comments/101/resolve',
    );
    app.adapter.on('DELETE', unresolveUrl, (_) => FakeResponse.empty(204));
    await app.go(const PullRequestDiffRoute(webApp, 42).location);
    await tester.tap(find.text('lib/app.dart'));
    await tester.pumpAndSettle();

    expect(find.text('Resolved'), findsOneWidget);
    await tester.tap(find.text('Unresolve'));
    await tester.pumpAndSettle();

    expect(app.adapter.countOf('DELETE', unresolveUrl), 1);
  });
}
