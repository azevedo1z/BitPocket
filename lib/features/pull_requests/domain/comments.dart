import 'package:bitpocket/features/pull_requests/domain/diff.dart';

final class InlineAnchor {
  const new({required this.path, this.from, this.to});

  final String path;
  final int? from;
  final int? to;
}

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
  });

  final int id;
  final int? parentId;
  final String author;
  final DateTime createdOn;
  final String text;
  final bool isDeleted;
  final bool isResolved;
  final InlineAnchor? inline;

  final String? revision;
}

final class CommentThread {
  const new(this.root, this.replies, {required this.isOutdated});

  final PullRequestComment root;
  final List<PullRequestComment> replies;

  final bool isOutdated;

  InlineAnchor? get inline => root.inline;
}

List<CommentThread> buildThreads(
  List<PullRequestComment> comments, {
  required String currentSource,
}) {
  final byId = {for (final comment in comments) comment.id: comment};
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
          final revision => !_sameCommit(revision, currentSource),
        },
      ),
  ];
}

bool _sameCommit(String a, String b) => a.startsWith(b) || b.startsWith(a);

List<CommentThread> generalThreads(List<CommentThread> threads) => [
  for (final thread in threads)
    if (thread.inline == null) thread,
];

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

typedef ThreadPlacement = ({
  Map<DiffLine, List<CommentThread>> byLine,
  List<CommentThread> unplaced,
});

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
