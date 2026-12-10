import 'package:bitpocket/features/pull_requests/domain/diff.dart';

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
