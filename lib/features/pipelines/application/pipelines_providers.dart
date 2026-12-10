import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pipelines/data/pipelines_data_providers.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/domain/step_log.dart';
import 'package:bitpocket/features/repositories/application/repositories_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

typedef PipelineRunKey = (RepositoryRef, String);

typedef PipelineStepKey = (RepositoryRef, String, String);

final FutureProviderFamily<List<PipelineRun>, RepositoryRef>
pipelineRunsProvider = FutureProvider.autoDispose
    .family<List<PipelineRun>, RepositoryRef>(
      (ref, repository) =>
          ref.watch(pipelineRepositoryProvider).runs(repository),
    );

typedef PipelineBuildKey = (RepositoryRef, int);

final FutureProviderFamily<PipelineRun?, PipelineBuildKey>
pipelineRunOfBuildProvider = FutureProvider.autoDispose
    .family<PipelineRun?, PipelineBuildKey>((ref, build) async {
      final (repository, buildNumber) = build;
      final runs = await ref.watch(pipelineRunsProvider(repository).future);
      for (final run in runs) {
        if (run.buildNumber == buildNumber) return run;
      }
      return null;
    });

final FutureProviderFamily<PipelineRun, PipelineRunKey> pipelineRunProvider =
    FutureProvider.autoDispose.family<PipelineRun, PipelineRunKey>(
      (ref, run) => ref.watch(pipelineRepositoryProvider).run(run.$1, run.$2),
    );

final FutureProviderFamily<List<PipelineStep>, PipelineRunKey>
pipelineStepsProvider = FutureProvider.autoDispose
    .family<List<PipelineStep>, PipelineRunKey>(
      (ref, run) => ref.watch(pipelineRepositoryProvider).steps(run.$1, run.$2),
    );

final class PinnedPipelines {
  const new({
    required this.hasPins,
    required this.runs,
    required this.failed,
    required this.isLoading,
  });

  final bool hasPins;

  final List<PipelineRun> runs;
  final List<RepositoryRef> failed;

  final bool isLoading;
}

final Provider<PinnedPipelines> pinnedPipelinesProvider =
    Provider.autoDispose<PinnedPipelines>((ref) {
      final pinned = ref.watch(pinnedRepositoriesProvider);
      final results = {
        for (final repository in pinned)
          repository: ref.watch(pipelineRunsProvider(repository)),
      };
      return PinnedPipelines(
        hasPins: pinned.isNotEmpty,
        runs: newestFirst([for (final result in results.values) ?result.value]),
        failed: [
          for (final MapEntry(key: repository, value: result)
              in results.entries)
            if (result is AsyncError) repository,
        ],
        isLoading: results.values.any((result) => result.isLoading),
      );
    });

final class StepLogView {
  const new(this.log, {this.isLoadingEarlier = false, this.earlierFailure});

  final StepLog log;
  final bool isLoadingEarlier;

  final Object? earlierFailure;
}

final AsyncNotifierProviderFamily<
  StepLogController,
  StepLogView,
  PipelineStepKey
>
stepLogProvider = AsyncNotifierProvider.autoDispose
    .family<StepLogController, StepLogView, PipelineStepKey>(
      StepLogController.new,
    );

class StepLogController extends AsyncNotifier<StepLogView> {
  new(this.step);

  final PipelineStepKey step;

  @override
  Future<StepLogView> build() async => StepLogView(await _read());

  Future<void> loadEarlier() async {
    final shown = state.value;
    if (shown == null || !shown.log.hasEarlier || shown.isLoadingEarlier) {
      return;
    }
    final loading = StepLogView(shown.log, isLoadingEarlier: true);
    state = AsyncData(loading);
    final result = await AsyncValue.guard(() => _read(before: shown.log));
    if (!ref.mounted || !identical(state.value, loading)) return;
    state = AsyncData(switch (result) {
      AsyncData(:final value) => StepLogView(value),
      _ => StepLogView(shown.log, earlierFailure: result.error),
    });
  }

  Future<StepLog> _read({StepLog? before}) {
    final (repository, runUuid, stepUuid) = step;
    return ref
        .read(pipelineRepositoryProvider)
        .stepLog(repository, runUuid, stepUuid, before: before);
  }
}
