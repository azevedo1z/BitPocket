import 'package:bitpocket/core/logging/app_logger.dart';
import 'package:bitpocket/core/logging/redactor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Redactor', () {
    final redactor = Redactor();

    test('removes an Authorization header value', () {
      expect(
        redactor.redact('Authorization: Basic dXNlcjpwYXNz'),
        isNot(contains('dXNlcjpwYXNz')),
      );
    });

    test('removes Basic and Bearer credentials anywhere in a line', () {
      final line = redactor.redact(
        'sent Basic dXNlcjpwYXNz and Bearer abc.def',
      );

      expect(line, isNot(contains('dXNlcjpwYXNz')));
      expect(line, isNot(contains('abc.def')));
    });

    test('removes email addresses', () {
      expect(
        redactor.redact('signed in as reviewer@example.com'),
        'signed in as <email>',
      );
    });

    test('removes registered secrets verbatim', () {
      final withSecret = Redactor()..addSecret('ATATT-not-a-real-token');

      expect(
        withSecret.redact('token=ATATT-not-a-real-token;'),
        'token=<secret>;',
      );
    });

    test('keeps commit hashes and paths intact', () {
      const hash = '0123456789abcdef0123456789abcdef01234567';
      const line = 'GET /2.0/repositories/ws/repo/commit/$hash -> 200';

      expect(redactor.redact(line), line);
    });
  });

  group('AppLogger', () {
    test('redacts every line it stores', () {
      final logger = AppLogger()..log('user reviewer@example.com signed in');

      expect(logger.lines.single, contains('<email>'));
    });

    test('keeps only the newest lines up to its capacity', () {
      final logger = AppLogger(capacity: 2)
        ..log('first')
        ..log('second')
        ..log('third');

      expect(logger.lines, hasLength(2));
      expect(logger.lines.first, endsWith('second'));
      expect(logger.lines.last, endsWith('third'));
    });

    test('prefixes each line with a UTC timestamp', () {
      final logger = AppLogger(clock: () => DateTime.utc(2026, 12, 5, 12))
        ..log('hello');

      expect(logger.lines.single, '2026-12-05T12:00:00.000Z hello');
    });
  });
}
