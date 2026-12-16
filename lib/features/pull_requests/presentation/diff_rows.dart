import 'dart:math' as math;

import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';

final class DiffRows {
  new(this._hunks, this._threads) {
    final placement = placeThreads(_threads, _hunks);
    var highestLine = 0;
    all = [
      for (final thread in placement.unplaced) DiffThreadRow(thread),
      for (final hunk in _hunks) ...[
        DiffHunkRow(hunk.header),
        for (final line in hunk.lines) ...[
          DiffLineRow(line),
          for (final thread
              in placement.byLine[line] ?? const <CommentThread>[])
            DiffThreadRow(thread),
        ],
      ],
    ];
    for (final hunk in _hunks) {
      for (final line in hunk.lines) {
        highestLine = math.max(
          highestLine,
          math.max(line.oldLine ?? 0, line.newLine ?? 0),
        );
      }
    }
    lineNumberDigits = '$highestLine'.length;
  }

  final List<DiffHunk> _hunks;
  final List<CommentThread> _threads;

  late final List<DiffRow> all;

  late final int lineNumberDigits;

  bool isOf(List<DiffHunk> hunks, List<CommentThread> threads) =>
      identical(hunks, _hunks) && identical(threads, _threads);
}

sealed class DiffRow {
  const new();
}

final class DiffHunkRow extends DiffRow {
  const new(this.header);

  final String header;
}

final class DiffLineRow extends DiffRow {
  const new(this.line);

  final DiffLine line;
}

final class DiffThreadRow extends DiffRow {
  const new(this.thread);

  final CommentThread thread;
}
