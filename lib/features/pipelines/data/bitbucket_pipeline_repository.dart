import 'dart:math';

import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/http/api_config.dart';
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
  static const int _logChunkBytes = 256 * 1024;

  final PageIterator _pages;
  final RequestCoordinator _coordinator;

  @override
  Future<List<PipelineRun>> runs(RepositoryRef repository) async {
    final page = await _pages.page(
      '${repositoryPath(repository)}/pipelines',
      PipelineRunDto.fromJson,
      query: {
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
      query: {
        'pagelen': ApiConfig.maxPageLength,
        'fields': pipelineStepsFields,
      },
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
        range: before == null ? _latestRange : _rangeBefore(before.firstByte),
      );
      return before?.withEarlier(chunk.bytes, firstByte: chunk.start) ??
          StepLog(bytes: chunk.bytes, firstByte: chunk.start);
    } on NotFound {
      return before ?? StepLog.empty();
    }
  }

  static const _latestRange = 'bytes=-$_logChunkBytes';

  static String _rangeBefore(int firstByte) =>
      'bytes=${max(0, firstByte - _logChunkBytes)}-${firstByte - 1}';

  static String _runPath(RepositoryRef repository, String uuid) =>
      '${repositoryPath(repository)}/pipelines/${Uri.encodeComponent(uuid)}';
}
