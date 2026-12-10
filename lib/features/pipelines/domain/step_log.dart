import 'dart:convert';

final class StepLog {
  new({required this.bytes, required this.firstByte});

  new empty() : this(bytes: const [], firstByte: 0);

  final List<int> bytes;

  final int firstByte;

  late final List<String> lines = _linesOf(bytes);

  bool get isEmpty => bytes.isEmpty;

  bool get hasEarlier => firstByte > 0;

  StepLog withEarlier(List<int> earlier, {required int firstByte}) =>
      StepLog(bytes: [...earlier, ...bytes], firstByte: firstByte);

  static final _ansiCode = RegExp(r'\x1B\[[0-9;?]*[A-Za-z]');

  static List<String> _linesOf(List<int> bytes) => const LineSplitter().convert(
    utf8.decode(bytes, allowMalformed: true).replaceAll(_ansiCode, ''),
  );
}
