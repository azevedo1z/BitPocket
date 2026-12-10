import 'dart:convert';

import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/domain/step_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PipelineStatus.from', () {
    const cases = {
      ('PENDING', null, null): PipelineStatus.pending,
      ('IN_PROGRESS', null, 'RUNNING'): PipelineStatus.running,
      ('IN_PROGRESS', null, 'PAUSED'): PipelineStatus.paused,
      ('IN_PROGRESS', null, null): PipelineStatus.running,
      ('COMPLETED', 'SUCCESSFUL', null): PipelineStatus.successful,
      ('COMPLETED', 'FAILED', null): PipelineStatus.failed,
      ('COMPLETED', 'ERROR', null): PipelineStatus.failed,
      ('COMPLETED', 'STOPPED', null): PipelineStatus.stopped,
      ('COMPLETED', 'EXPIRED', null): PipelineStatus.stopped,
      ('COMPLETED', 'NOT_RUN', null): PipelineStatus.notRun,
      ('COMPLETED', 'SOMETHING_NEW', null): PipelineStatus.unknown,
      ('SOMETHING_NEW', null, null): PipelineStatus.unknown,
      (null, null, null): PipelineStatus.unknown,
    };

    for (final MapEntry(key: (state, result, stage), value: expected)
        in cases.entries) {
      test('$state / $result / $stage is ${expected.name}', () {
        expect(
          PipelineStatus.from(state: state, result: result, stage: stage),
          expected,
        );
      });
    }
  });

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
    StepLog logOf(String text, {int firstByte = 0, int? total}) => StepLog(
      bytes: utf8.encode(text),
      firstByte: firstByte,
      totalBytes: total ?? firstByte + utf8.encode(text).length,
    );

    test('splits lines and drops terminal colour codes', () {
      final log = logOf('\x1B[32m+ flutter test\x1B[0m\r\nAll tests passed!\n');

      expect(log.lines, ['+ flutter test', 'All tests passed!']);
    });

    test('asks for the last chunk first', () {
      expect(StepLog.latestRange, 'bytes=-262144');
    });

    test('asks for the chunk that ends where the shown part starts', () {
      expect(logOf('x', firstByte: 300000).earlierRange, 'bytes=37856-299999');
      expect(logOf('x', firstByte: 1000).earlierRange, 'bytes=0-999');
    });

    test('has nothing earlier once it starts at the first byte', () {
      expect(logOf('x', firstByte: 1).hasEarlier, isTrue);
      expect(logOf('x').hasEarlier, isFalse);
    });

    test('a line and a character cut by a chunk boundary are whole again '
        'once the earlier chunk arrives', () {
      final whole = utf8.encode('first line\nação concluída\nlast line\n');
      // Cuts inside the two-byte "ç".
      final cut = whole.indexOf(0xC3) + 1;
      final shown = StepLog(
        bytes: whole.sublist(cut),
        firstByte: cut,
        totalBytes: whole.length,
      );

      final joined = shown.withEarlier((
        bytes: whole.sublist(0, cut),
        start: 0,
        total: whole.length,
      ));

      expect(joined.lines, ['first line', 'ação concluída', 'last line']);
      expect(joined.hasEarlier, isFalse);
    });

    test('an empty log has no lines', () {
      expect(StepLog.empty().isEmpty, isTrue);
      expect(StepLog.empty().lines, isEmpty);
    });
  });
}
