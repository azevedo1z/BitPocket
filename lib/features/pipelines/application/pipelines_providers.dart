import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/features/pipelines/data/pipelines_data_providers.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/domain/step_log.dart';
import 'package:bitpocket/features/repositories/application/repositories_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// A run: its repository and uuid.
typedef PipelineRunKey = (RepositoryRef, String);

/// A step of a run: repository, run uuid and step uuid.
typedef PipelineStepKey = (RepositoryRef, String, String);

/// The latest runs of a repository; one request, shared by the repository's
/// tab and the Pipelines destination.
final FutureProviderFamily<List<PipelineRun>, RepositoryRef>
pipelineRunsProvider = FutureProvider.autoDispose
    .family<List<PipelineRun>, RepositoryRef>(
      (ref, repository) =>
          ref.watch(pipelineRepositoryProvider).runs(repository),
    );

final FutureProviderFamily<PipelineRun, PipelineRunKey> pipelineRunProvider =
    FutureProvider.autoDispose.family<PipelineRun, PipelineRunKey>(
      (ref, run) => ref.watch(pipelineRepositoryProvider).run(run.$1, run.$2),
    );

final FutureProviderFamily<List<PipelineStep>, PipelineRunKey>
pipelineStepsProvider = FutureProvider.autoDispose
    .family<List<PipelineStep>, PipelineRunKey>(
      (ref, run) => ref.watch(pipelineRepositoryProvider).steps(run.$1, run.$2),
    );

/// The Pipelines destination: runs of the pinned repositories only, so its
/// cost is one request per pin (D3).
final class PinnedPipelines {
  const new({
    required this.hasPins,
    required this.runs,
    required this.failures,
    required this.isLoading,
  });

  final bool hasPins;

  /// Of the repositories that loaded, newest first.
  final List<PipelineRun> runs;
  final Map<RepositoryRef, ApiFailure> failures;

  /// Some repository is still loading.
  final bool isLoading;
}

final Provider<PinnedPipelines>
pinnedPipelinesProvider = Provider.autoDispose<PinnedPipelines>((ref) {
  final pinned = ref.watch(pinnedRepositoriesProvider);
  final results = {
    for (final repository in pinned)
      repository: ref.watch(pipelineRunsProvider(repository)),
  };
  return PinnedPipelines(
    hasPins: pinned.isNotEmpty,
    runs: newestFirst([for (final result in results.values) ?result.value]),
    failures: {
      for (final MapEntry(key: repository, value: result) in results.entries)
        if (result case AsyncError(:final ApiFailure error)) repository: error,
    },
    isLoading: results.values.any((result) => result.isLoading),
  );
});

/// What the log screen shows: the log read so far and how the last request
/// for an earlier chunk is going.
final class StepLogView {
  const new(this.log, {this.isLoadingEarlier = false, this.earlierFailure});

  final StepLog log;
  final bool isLoadingEarlier;

  /// Why the last earlier chunk did not load; the log shown is kept.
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

/// A step's log: its end first, earlier chunks on request.
class StepLogController extends AsyncNotifier<StepLogView> {
  new(this.step);

  final PipelineStepKey step;

  @override
  Future<StepLogView> build() async => StepLogView(await _read());

  /// Adds the chunk before what is shown. Ignored while one is loading.
  Future<void> loadEarlier() async {
    final shown = state.value;
    if (shown == null || !shown.log.hasEarlier || shown.isLoadingEarlier) {
      return;
    }
    state = AsyncData(StepLogView(shown.log, isLoadingEarlier: true));
    final result = await AsyncValue.guard(() => _read(before: shown.log));
    if (!ref.mounted) return;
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
