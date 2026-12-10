import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/domain/step_log.dart';

abstract interface class PipelineRepository {
  /// The latest runs of [repository], newest first (one page).
  Future<List<PipelineRun>> runs(RepositoryRef repository);

  Future<PipelineRun> run(RepositoryRef repository, String uuid);

  Future<List<PipelineStep>> steps(RepositoryRef repository, String runUuid);

  /// The end of a step's log, or, given [before], that log with the chunk
  /// before it added. A step without a log yet gives an empty one.
  Future<StepLog> stepLog(
    RepositoryRef repository,
    String runUuid,
    String stepUuid, {
    StepLog? before,
  });
}
