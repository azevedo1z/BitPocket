import 'dart:convert';

import 'package:bitpocket/core/http/request_coordinator.dart';

const int logChunkBytes = 256 * 1024;

final class StepLog {
  new({required this.bytes, required this.firstByte, required this.totalBytes});

  new empty() : this(bytes: const [], firstByte: 0, totalBytes: 0);

  factory fromChunk(ByteRange chunk) => StepLog(
    bytes: chunk.bytes,
    firstByte: chunk.start,
    totalBytes: chunk.total,
  );

  final List<int> bytes;

  final int firstByte;
  final int totalBytes;

  late final List<String> lines = _linesOf(bytes);

  bool get isEmpty => bytes.isEmpty;

  bool get hasEarlier => firstByte > 0;

  String get earlierRange {
    final from = firstByte > logChunkBytes ? firstByte - logChunkBytes : 0;
    return 'bytes=$from-${firstByte - 1}';
  }

  StepLog withEarlier(ByteRange earlier) => StepLog(
    bytes: [...earlier.bytes, ...bytes],
    firstByte: earlier.start,
    totalBytes: totalBytes,
  );

  static const latestRange = 'bytes=-$logChunkBytes';

  static final _ansiCode = RegExp(r'\x1B\[[0-9;?]*[A-Za-z]');

  static List<String> _linesOf(List<int> bytes) {
    final text = utf8
        .decode(bytes, allowMalformed: true)
        .replaceAll(_ansiCode, '');
    final lines = const LineSplitter().convert(text);
    return lines;
  }
}
