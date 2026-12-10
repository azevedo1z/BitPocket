import 'package:bitpocket/features/pull_requests/domain/diff.dart';

/// Where an inline comment points: [to] is a new-file line (added or
/// context), [from] an old-file line (removed).
final class InlineAnchor {
  const new({required this.path, this.from, this.to});

  final String path;
  final int? from;
  final int? to;
}

/// Where a new comment on [line] of [path] points: added and context lines
/// by their new-file number, removed lines by their old-file number.
InlineAnchor anchorFor(String path, DiffLine line) => switch (line.kind) {
  DiffLineKind.removed => InlineAnchor(path: path, from: line.oldLine),
  DiffLineKind.added ||
  DiffLineKind.context => InlineAnchor(path: path, to: line.newLine),
};

final class PullRequestComment {
  const new({
    required this.id,
    required this.author,
    required this.createdOn,
    required this.text,
    required this.isDeleted,
    required this.isResolved,
    this.parentId,
    this.inline,
    this.revision,
    this.webUrl,
  });

  final int id;
  final int? parentId;
  final String author;
  final DateTime createdOn;
  final String text;
  final bool isDeleted;
  final bool isResolved;
  final InlineAnchor? inline;

  /// The source and destination commits the comment was made on, read from
  /// its code link (Findings F5); null when unknown.
  final ({String source, String destination})? revision;

  /// The comment on bitbucket.org, where an earlier revision can be read
  /// in its own context.
  final Uri? webUrl;
}

/// A root comment and its replies, oldest first.
final class CommentThread {
  const new(this.root, this.replies, {required this.isOutdated});

  final PullRequestComment root;
  final List<PullRequestComment> replies;

  /// Made on an earlier revision of the pull request: its line numbers no
  /// longer match, so it is shown at the top of its file (user decision
  /// 2026-12-05).
  final bool isOutdated;

  InlineAnchor? get inline => root.inline;
}

/// Groups comments into threads. A reply to a reply joins the thread of its
/// root. A thread is outdated when its root was made on another source
/// commit than [currentSource] (hashes may be abbreviated). The destination
/// is not compared: it follows the target branch, which moves without the
/// pull request changing (checked against real responses, 2026-12-10).
List<CommentThread> buildThreads(
  List<PullRequestComment> comments, {
  required String currentSource,
}) {
  final byId = {for (final comment in comments) comment.id: comment};
  // Walks up the parents; a missing parent or a cycle ends the walk.
  int rootOf(PullRequestComment comment) {
    var current = comment;
    final seen = {current.id};
    while (true) {
      final parentId = current.parentId;
      final parent = parentId == null ? null : byId[parentId];
      if (parent == null || !seen.add(parent.id)) return current.id;
      current = parent;
    }
  }

  final replies = <int, List<PullRequestComment>>{};
  final roots = <PullRequestComment>[];
  for (final comment in comments) {
    final root = rootOf(comment);
    if (root == comment.id) {
      roots.add(comment);
    } else {
      replies.putIfAbsent(root, () => []).add(comment);
    }
  }
  int byDate(PullRequestComment a, PullRequestComment b) =>
      a.createdOn.compareTo(b.createdOn);
  roots.sort(byDate);

  return [
    for (final root in roots)
      CommentThread(
        root,
        (replies[root.id] ?? [])..sort(byDate),
        isOutdated: switch (root.revision) {
          null => false,
          (:final source, destination: _) => !_sameCommit(
            source,
            currentSource,
          ),
        },
      ),
  ];
}

bool _sameCommit(String a, String b) => a.startsWith(b) || b.startsWith(a);

/// Inline threads by the path of their file; general comments are left out.
Map<String, List<CommentThread>> inlineThreadsByPath(
  List<CommentThread> threads,
) {
  final byPath = <String, List<CommentThread>>{};
  for (final thread in threads) {
    if (thread.inline case InlineAnchor(:final path)) {
      (byPath[path] ??= []).add(thread);
    }
  }
  return byPath;
}

/// Where a file's threads show in its diff: after the line they point at
/// (`byLine`, keyed by identity), or `unplaced` when no shown line matches
/// (earlier revision, or a line outside the hunks).
typedef ThreadPlacement = ({
  Map<DiffLine, List<CommentThread>> byLine,
  List<CommentThread> unplaced,
});

/// Places [threads] of one file on the lines of its [hunks], in one pass
/// over each.
ThreadPlacement placeThreads(
  List<CommentThread> threads,
  List<DiffHunk> hunks,
) {
  final onNewLine = <int, List<CommentThread>>{};
  final onOldLine = <int, List<CommentThread>>{};
  for (final thread in threads) {
    if (thread.isOutdated) continue;
    switch (thread.inline) {
      case InlineAnchor(:final to?):
        (onNewLine[to] ??= []).add(thread);
      case InlineAnchor(:final from?):
        (onOldLine[from] ??= []).add(thread);
      case _:
    }
  }
  final byLine = Map<DiffLine, List<CommentThread>>.identity();
  final placed = Set<CommentThread>.identity();
  for (final hunk in hunks) {
    for (final line in hunk.lines) {
      final here = [
        ...?onNewLine[line.newLine],
        // An added line has no old number to be pointed at.
        if (line.kind != DiffLineKind.added) ...?onOldLine[line.oldLine],
      ];
      if (here.isEmpty) continue;
      byLine[line] = here;
      placed.addAll(here);
    }
  }
  return (
    byLine: byLine,
    unplaced: [
      for (final thread in threads)
        if (!placed.contains(thread)) thread,
    ],
  );
}
