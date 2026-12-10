import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/api_paths.dart';
import 'package:bitpocket/core/http/json_parsing.dart';
import 'package:bitpocket/core/http/page_iterator.dart';
import 'package:bitpocket/core/http/request_coordinator.dart';
import 'package:bitpocket/features/pipelines/data/pipeline_dtos.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline_repository.dart';
import 'package:bitpocket/features/pipelines/domain/step_log.dart';

class BitbucketPipelineRepository implements PipelineRepository {
  const new(this._pages, this._coordinator);

  static const _runsPageLength = '20';
  static const _stepsPageLength = '100';

  final PageIterator _pages;
  final RequestCoordinator _coordinator;

  @override
  Future<List<PipelineRun>> runs(RepositoryRef repository) async {
    final page = await _pages.page(
      '${repositoryPath(repository)}/pipelines',
      PipelineRunDto.fromJson,
      query: {
        // The API lists the oldest first unless told otherwise (F7).
        'sort': '-created_on',
        'pagelen': _runsPageLength,
        'fields': pipelineRunsFields,
      },
    );
    return [for (final run in page.items) run.toEntity(repository)];
  }

  @override
  Future<PipelineRun> run(RepositoryRef repository, String uuid) async {
    final json = await _coordinator.getJson(
      _runPath(repository, uuid),
      query: {'fields': pipelineRunFields},
    );
    return parseOrServerFailure(
      json,
      PipelineRunDto.fromJson,
    ).toEntity(repository);
  }

  @override
  Future<List<PipelineStep>> steps(
    RepositoryRef repository,
    String runUuid,
  ) async {
    final steps = await _pages.all(
      '${_runPath(repository, runUuid)}/steps',
      PipelineStepDto.fromJson,
      query: {'pagelen': _stepsPageLength, 'fields': pipelineStepsFields},
    );
    return [for (final step in steps) step.toEntity()];
  }

  @override
  Future<StepLog> stepLog(
    RepositoryRef repository,
    String runUuid,
    String stepUuid, {
    StepLog? before,
  }) async {
    final path =
        '${_runPath(repository, runUuid)}/steps/'
        '${Uri.encodeComponent(stepUuid)}/log';
    try {
      final chunk = await _coordinator.getRedirectedRange(
        path,
        range: before?.earlierRange ?? StepLog.latestRange,
      );
      return before?.withEarlier(chunk) ?? StepLog.fromChunk(chunk);
    } on NotFound {
      // A step that has not started has no log.
      return before ?? StepLog.empty();
    }
  }

  static String _runPath(RepositoryRef repository, String uuid) =>
      '${repositoryPath(repository)}/pipelines/${Uri.encodeComponent(uuid)}';
}
