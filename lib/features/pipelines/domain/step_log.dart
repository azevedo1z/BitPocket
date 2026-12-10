import 'dart:convert';

import 'package:bitpocket/core/http/request_coordinator.dart';

/// How much of a log one request reads. Logs reach megabytes (2.86 MB seen,
/// Findings F7); the end is what a failed build is read for.
const int logChunkBytes = 256 * 1024;

/// The part of a step's log read so far: always its end, growing backwards.
final class StepLog {
  new({required this.bytes, required this.firstByte, required this.totalBytes});

  /// A step that has written nothing yet.
  new empty() : this(bytes: const [], firstByte: 0, totalBytes: 0);

  factory fromChunk(ByteRange chunk) => StepLog(
    bytes: chunk.bytes,
    firstByte: chunk.start,
    totalBytes: chunk.total,
  );

  final List<int> bytes;

  /// Offset of [bytes] in the whole log; 0 once everything is read.
  final int firstByte;
  final int totalBytes;

  /// Decoded as one piece, so a character or a line cut by a chunk boundary
  /// is whole again once the earlier chunk arrives.
  late final List<String> lines = _linesOf(bytes);

  bool get isEmpty => bytes.isEmpty;

  bool get hasEarlier => firstByte > 0;

  /// The `Range` header value for the chunk before this one.
  String get earlierRange {
    final from = firstByte > logChunkBytes ? firstByte - logChunkBytes : 0;
    return 'bytes=$from-${firstByte - 1}';
  }

  /// This log with the chunk that ends where it starts put in front.
  StepLog withEarlier(ByteRange earlier) => StepLog(
    bytes: [...earlier.bytes, ...bytes],
    firstByte: earlier.start,
    totalBytes: totalBytes,
  );

  /// The `Range` header value for the end of a log.
  static const latestRange = 'bytes=-$logChunkBytes';

  /// Colour and cursor codes a terminal would interpret.
  static final _ansiCode = RegExp(r'\x1B\[[0-9;?]*[A-Za-z]');

  static List<String> _linesOf(List<int> bytes) {
    final text = utf8
        .decode(bytes, allowMalformed: true)
        .replaceAll(_ansiCode, '');
    final lines = const LineSplitter().convert(text);
    return lines;
  }
}
