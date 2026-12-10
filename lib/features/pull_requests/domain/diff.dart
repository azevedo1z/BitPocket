/// How a file changed in a pull request (diffstat).
enum FileChange { added, modified, removed, renamed }

/// A file of the diffstat; its diff is fetched only when shown (S3).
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

  /// The path the diff endpoint and inline comments use.
  String get path => newPath ?? oldPath!;

  int get changedLines => linesAdded + linesRemoved;

  /// Above [tooLargeThreshold] the app sends the user to the browser.
  bool get isTooLarge => changedLines > tooLargeThreshold;
}

/// Changed lines above which a file's diff is not loaded (Findings F6).
const tooLargeThreshold = 2000;

enum DiffLineKind { added, removed, context }

final class DiffLine {
  const new(this.kind, this.text, {this.oldLine, this.newLine});

  final DiffLineKind kind;
  final String text;

  /// Line number in the old file; null for added lines.
  final int? oldLine;

  /// Line number in the new file; null for removed lines.
  final int? newLine;
}

final class DiffHunk {
  const new(this.header, this.lines);

  /// The `@@ -a,b +c,d @@` line, shown as a separator.
  final String header;
  final List<DiffLine> lines;
}

/// One file's parsed unified diff.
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

/// Parses the unified diff of a single file (`git diff` format).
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
    // A file stored with CRLF endings keeps its carriage returns.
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
    // `\ No newline at end of file` and trailing empty lines carry no code.
  }
  closeHunk();
  return TextDiff(hunks);
}
