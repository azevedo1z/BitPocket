import 'dart:convert';

import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/domain/step_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('newestFirst merges the runs of several repositories by start time', () {
    PipelineRun run(int number, int day) => PipelineRun(
      repository: const RepositoryRef(workspace: 'acme', slug: 'api'),
      uuid: '{$number}',
      buildNumber: number,
      status: PipelineStatus.successful,
      trigger: PipelineTrigger.push,
      target: const BranchTarget('main'),
      createdOn: DateTime.utc(2026, 12, day),
    );

    final merged = newestFirst([
      [run(1, 3), run(2, 1)],
      [run(3, 2)],
    ]);

    expect([for (final run in merged) run.buildNumber], [1, 3, 2]);
  });

  group('StepLog', () {
    StepLog logOf(String text, {int firstByte = 0}) =>
        StepLog(bytes: utf8.encode(text), firstByte: firstByte);

    test('splits lines and drops terminal colour codes', () {
      final log = logOf('\x1B[32m+ flutter test\x1B[0m\r\nAll tests passed!\n');

      expect(log.lines, ['+ flutter test', 'All tests passed!']);
    });

    test('has nothing earlier once it starts at the first byte', () {
      expect(logOf('x', firstByte: 1).hasEarlier, isTrue);
      expect(logOf('x').hasEarlier, isFalse);
    });

    test('a line and a character cut by a chunk boundary are whole again '
        'once the earlier chunk arrives', () {
      final whole = utf8.encode('first line\nação concluída\nlast line\n');
      final cut = whole.indexOf(0xC3) + 1;
      final shown = StepLog(bytes: whole.sublist(cut), firstByte: cut);

      final joined = shown.withEarlier(whole.sublist(0, cut), firstByte: 0);

      expect(joined.lines, ['first line', 'ação concluída', 'last line']);
      expect(joined.hasEarlier, isFalse);
    });

    test('an empty log has no lines', () {
      expect(StepLog.empty().isEmpty, isTrue);
      expect(StepLog.empty().lines, isEmpty);
    });
  });
}
