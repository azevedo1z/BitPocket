import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:flutter_test/flutter_test.dart';

const _diff = r'''
diff --git a/lib/app.dart b/lib/app.dart
index 1111111..2222222 100644
--- a/lib/app.dart
+++ b/lib/app.dart
@@ -1,4 +1,5 @@
 import 'a.dart';
-import 'b.dart';
+import 'c.dart';
+import 'd.dart';
 
 void main() {}
@@ -20,2 +21,2 @@ class App {
-  final x = 1;
+  final x = 2;
\ No newline at end of file
''';

PullRequestComment _comment(
  int id, {
  int? parent,
  int minute = 0,
  ({String source, String destination})? revision,
}) => PullRequestComment(
  id: id,
  parentId: parent,
  author: 'A',
  createdOn: DateTime.utc(2026, 12, 5, 12, minute),
  text: 'c$id',
  isDeleted: false,
  isResolved: false,
  inline: const InlineAnchor(path: 'lib/app.dart', to: 2),
  revision: revision,
);

void main() {
  group('parseFileDiff', () {
    test('numbers added, removed and context lines per hunk', () {
      final diff = parseFileDiff(_diff) as TextDiff;

      expect(diff.hunks, hasLength(2));
      final first = diff.hunks.first.lines;
      expect(
        [for (final l in first) l.kind],
        [
          DiffLineKind.context,
          DiffLineKind.removed,
          DiffLineKind.added,
          DiffLineKind.added,
          DiffLineKind.context,
          DiffLineKind.context,
        ],
      );
      expect((first[1].oldLine, first[1].newLine), (2, null));
      expect((first[3].oldLine, first[3].newLine), (null, 3));
      expect((first[5].oldLine, first[5].newLine), (4, 5));
      expect(first[2].text, "import 'c.dart';");
    });

    test('starts each hunk at its header line numbers', () {
      final second = (parseFileDiff(_diff) as TextDiff).hunks[1];

      expect(second.header, startsWith('@@ -20,2 +21,2 @@'));
      expect(second.lines.first.oldLine, 20);
      expect(second.lines.last.newLine, 21);
      expect(second.lines, hasLength(2));
    });

    test('recognises a binary file', () {
      expect(
        parseFileDiff(
          'diff --git a/i.png b/i.png\nBinary files a/i.png and b/i.png differ\n',
        ),
        isA<BinaryDiff>(),
      );
    });

    test('a file with CRLF endings loses its carriage returns', () {
      final diff = parseFileDiff('@@ -1 +1 @@\r\n-old\r\n+new\r\n') as TextDiff;

      expect(
        [for (final line in diff.hunks.single.lines) line.text],
        ['old', 'new'],
      );
    });

    test('an empty diff has no hunks', () {
      expect((parseFileDiff('') as TextDiff).hunks, isEmpty);
    });
  });

  test('a file is too large above the threshold', () {
    DiffFile file(int added) => DiffFile(
      change: FileChange.modified,
      oldPath: 'a',
      newPath: 'a',
      linesAdded: added,
      linesRemoved: 0,
    );

    expect(file(tooLargeThreshold).isTooLarge, isFalse);
    expect(file(tooLargeThreshold + 1).isTooLarge, isTrue);
  });

  group('buildThreads', () {
    const currentSource = 'abcdef1234567890';

    List<CommentThread> threads(List<PullRequestComment> comments) =>
        buildThreads(comments, currentSource: currentSource);

    test('groups replies, including replies to replies, under their root', () {
      final result = threads([
        _comment(3, parent: 2, minute: 3),
        _comment(1, minute: 1),
        _comment(2, parent: 1, minute: 2),
        _comment(9, minute: 9),
      ]);

      expect([for (final t in result) t.root.id], [1, 9]);
      expect([for (final r in result.first.replies) r.id], [2, 3]);
    });

    test('a thread on the current revision is not outdated, with abbreviated '
        'hashes', () {
      final thread = threads([
        _comment(
          1,
          revision: (source: 'abcdef123456', destination: '987654321'),
        ),
      ]).single;

      expect(thread.isOutdated, isFalse);
    });

    test('a thread made on an earlier revision is outdated', () {
      final thread = threads([
        _comment(
          1,
          revision: (source: '0000000aaaaa', destination: '987654321'),
        ),
      ]).single;

      expect(thread.isOutdated, isTrue);
    });

    test('a target branch that moved does not make a thread outdated', () {
      final thread = threads([
        _comment(
          1,
          revision: (source: 'abcdef123456', destination: '111111111'),
        ),
      ]).single;

      expect(thread.isOutdated, isFalse);
    });

    test('a reply whose parent is missing becomes a root', () {
      expect(threads([_comment(5, parent: 404)]).single.root.id, 5);
    });
  });
}
