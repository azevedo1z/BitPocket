import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/domain/step_log.dart';

abstract interface class PipelineRepository {
  Future<List<PipelineRun>> runs(RepositoryRef repository);

  Future<PipelineRun> run(RepositoryRef repository, String uuid);

  Future<List<PipelineStep>> steps(RepositoryRef repository, String runUuid);

  Future<StepLog> stepLog(
    RepositoryRef repository,
    String runUuid,
    String stepUuid, {
    StepLog? before,
  });
}
