import 'dart:async';
import 'dart:convert';

import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:bitpocket/features/pipelines/data/pipelines_data_providers.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline_repository.dart';
import 'package:bitpocket/features/pipelines/domain/step_log.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _api = RepositoryRef(workspace: 'acme', slug: 'api');

StepLog _log(String text, {required int firstByte}) =>
    StepLog(bytes: utf8.encode(text), firstByte: firstByte);

final class _ScriptedLogs implements PipelineRepository {
  new(this.latest);

  StepLog latest;
  final Completer<StepLog> earlier = Completer();

  @override
  Future<StepLog> stepLog(
    RepositoryRef repository,
    String runUuid,
    String stepUuid, {
    StepLog? before,
  }) => before == null ? Future.syncValue(latest) : earlier.future;

  @override
  Future<List<PipelineRun>> runs(RepositoryRef repository) =>
      throw UnimplementedError();

  @override
  Future<PipelineRun> run(RepositoryRef repository, String uuid) =>
      throw UnimplementedError();

  @override
  Future<List<PipelineStep>> steps(RepositoryRef repository, String runUuid) =>
      throw UnimplementedError();
}

void main() {
  test('earlier lines that arrive after a reload do not replace the '
      'reloaded log', () async {
    final logs = _ScriptedLogs(_log('old end\n', firstByte: 10));
    final container = ProviderContainer.test(
      overrides: [pipelineRepositoryProvider.overrideWithValue(logs)],
    );
    final log = stepLogProvider((_api, '{run}', '{step}'));
    container.listen(log, (_, _) {});
    await container.read(log.future);

    final loadingEarlier = container.read(log.notifier).loadEarlier();
    logs.latest = _log('fresh end\n', firstByte: 20);
    await container.refresh(log.future);
    logs.earlier.complete(_log('old start\nold end\n', firstByte: 0));
    await loadingEarlier;

    final shown = container.read(log).requireValue;
    expect(shown.log.lines, ['fresh end']);
    expect(shown.isLoadingEarlier, isFalse);
  });
}
