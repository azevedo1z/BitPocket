import 'dart:collection';

import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/logging/redactor.dart';

/// In-memory log of the most recent lines, each redacted before storage.
class AppLogger {
  new({
    Redactor? redactor,
    this._clock = DateTime.now,
    this.capacity = defaultCapacity,
  }) : redactor = redactor ?? Redactor();

  static const defaultCapacity = 2000;

  final Redactor redactor;
  final int capacity;
  final Clock _clock;
  final Queue<String> _lines = Queue();

  List<String> get lines => List.unmodifiable(_lines);

  void log(String message) {
    _lines.add(
      '${_clock().toUtc().toIso8601String()} '
      '${redactor.redact(message)}',
    );
    while (_lines.length > capacity) {
      _lines.removeFirst();
    }
  }
}
