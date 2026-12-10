enum FileChange { added, modified, removed, renamed }

final class DiffFile {
  const new({
    required this.change,
    required this.oldPath,
    required this.newPath,
    required this.linesAdded,
    required this.linesRemoved,
  });

  final FileChange change;
  final String? oldPath;
  final String? newPath;
  final int linesAdded;
  final int linesRemoved;

  String get path => newPath ?? oldPath!;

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

final _hunkHeader = RegExp(r'^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@');

FileDiff parseFileDiff(String text) {
  final hunks = <DiffHunk>[];
  String? header;
  var lines = <DiffLine>[];
  var oldLine = 0;
  var newLine = 0;

  void closeHunk() {
    if (header case final current?) hunks.add(DiffHunk(current, lines));
  }

  for (final line in text.split('\n')) {
    final raw = line.endsWith('\r') ? line.substring(0, line.length - 1) : line;
    final start = _hunkHeader.firstMatch(raw);
    if (start != null) {
      closeHunk();
      header = raw;
      lines = [];
      oldLine = int.parse(start.group(1)!);
      newLine = int.parse(start.group(2)!);
      continue;
    }
    if (header == null) {
      if (raw.startsWith('Binary files ')) return const BinaryDiff();
      continue;
    }
    if (raw.startsWith('+')) {
      lines.add(
        DiffLine(DiffLineKind.added, raw.substring(1), newLine: newLine++),
      );
    } else if (raw.startsWith('-')) {
      lines.add(
        DiffLine(DiffLineKind.removed, raw.substring(1), oldLine: oldLine++),
      );
    } else if (raw.startsWith(' ')) {
      lines.add(
        DiffLine(
          DiffLineKind.context,
          raw.substring(1),
          oldLine: oldLine++,
          newLine: newLine++,
        ),
      );
    }
  }
  closeHunk();
  return TextDiff(hunks);
}
