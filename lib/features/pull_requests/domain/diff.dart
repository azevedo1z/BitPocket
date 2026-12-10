enum FileChange { added, modified, removed, renamed }

final class DiffFile {
  const new({
    required this.change,
    required this.path,
    required this.oldPath,
    required this.newPath,
    required this.linesAdded,
    required this.linesRemoved,
  });

  final FileChange change;
  final String path;
  final String? oldPath;
  final String? newPath;
  final int linesAdded;
  final int linesRemoved;

  int get changedLines => linesAdded + linesRemoved;

  bool get isTooLarge => changedLines > tooLargeThreshold;
}

const tooLargeThreshold = 2000;

enum DiffLineKind { added, removed, context }

final class DiffLine {
  const new(this.kind, this.text, {this.oldLine, this.newLine});

  final DiffLineKind kind;
  final String text;

  final int? oldLine;

  final int? newLine;
}

final class DiffHunk {
  const new(this.header, this.lines);

  final String header;
  final List<DiffLine> lines;
}

sealed class FileDiff {
  const new();
}

final class TextDiff extends FileDiff {
  const new(this.hunks);

  final List<DiffHunk> hunks;
}

final class BinaryDiff extends FileDiff {
  const new();
}
