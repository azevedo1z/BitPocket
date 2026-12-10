import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pipeline_dtos.freezed.dart';
part 'pipeline_dtos.g.dart';

@freezed
abstract class PipelineNameDto with _$PipelineNameDto {
  const factory({String? name}) = _PipelineNameDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$PipelineNameDtoFromJson(json);
}

@freezed
abstract class PipelineStateDto with _$PipelineStateDto {
  const factory({
    String? name,
    PipelineNameDto? result,
    PipelineNameDto? stage,
  }) = _PipelineStateDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$PipelineStateDtoFromJson(json);
}

@freezed
abstract class PipelinePullRequestDto with _$PipelinePullRequestDto {
  const factory({required int id}) = _PipelinePullRequestDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$PipelinePullRequestDtoFromJson(json);
}

@freezed
abstract class PipelineTargetDto with _$PipelineTargetDto {
  const factory({
    String? refType,
    String? refName,
    String? source,
    PipelinePullRequestDto? pullrequest,
  }) = _PipelineTargetDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$PipelineTargetDtoFromJson(json);
}

@freezed
abstract class PipelineRunDto with _$PipelineRunDto {
  const factory({
    required String uuid,
    required int buildNumber,
    required DateTime createdOn,
    int? durationInSeconds,
    PipelineStateDto? state,
    PipelineNameDto? trigger,
    PipelineTargetDto? target,
  }) = _PipelineRunDto;

  factory fromJson(Map<String, dynamic> json) => _$PipelineRunDtoFromJson(json);
}

@freezed
abstract class PipelineStepDto with _$PipelineStepDto {
  const factory({
    required String uuid,
    String? name,
    int? durationInSeconds,
    PipelineStateDto? state,
  }) = _PipelineStepDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$PipelineStepDtoFromJson(json);
}

const pipelineRunFields =
    'uuid,build_number,created_on,duration_in_seconds,'
    'state.name,state.result.name,state.stage.name,trigger.name,'
    'target.ref_type,target.ref_name,target.source,target.pullrequest.id';

const pipelineRunsFields =
    'next,values.uuid,values.build_number,values.created_on,'
    'values.duration_in_seconds,values.state.name,values.state.result.name,'
    'values.state.stage.name,values.trigger.name,values.target.ref_type,'
    'values.target.ref_name,values.target.source,values.target.pullrequest.id';

const pipelineStepsFields =
    'next,values.uuid,values.name,values.duration_in_seconds,'
    'values.state.name,values.state.result.name,values.state.stage.name';

extension PipelineStateDtoMapper on PipelineStateDto? {
  PipelineStatus toStatus() =>
      switch ((this?.name, this?.result?.name, this?.stage?.name)) {
        ('PENDING' || 'READY', _, _) => PipelineStatus.pending,
        ('IN_PROGRESS', _, 'PAUSED' || 'HALTED') => PipelineStatus.paused,
        ('IN_PROGRESS', _, _) => PipelineStatus.running,
        ('COMPLETED', 'SUCCESSFUL', _) => PipelineStatus.successful,
        ('COMPLETED', 'FAILED' || 'ERROR', _) => PipelineStatus.failed,
        ('COMPLETED', 'STOPPED' || 'EXPIRED', _) => PipelineStatus.stopped,
        ('COMPLETED', 'NOT_RUN' || 'SKIPPED', _) => PipelineStatus.notRun,
        _ => PipelineStatus.unknown,
      };
}

extension PipelineRunDtoMapper on PipelineRunDto {
  PipelineRun toEntity(RepositoryRef repository) => PipelineRun(
    repository: repository,
    uuid: uuid,
    buildNumber: buildNumber,
    status: state.toStatus(),
    trigger: switch (trigger?.name) {
      'PUSH' => PipelineTrigger.push,
      'MANUAL' => PipelineTrigger.manual,
      'SCHEDULE' => PipelineTrigger.schedule,
      _ => PipelineTrigger.other,
    },
    target: switch (target) {
      PipelineTargetDto(:final pullrequest?, :final source) =>
        PullRequestTarget(pullrequest.id, sourceBranch: source),
      PipelineTargetDto(refType: 'branch', :final refName?) => BranchTarget(
        refName,
      ),
      PipelineTargetDto(:final refName?) => RefTarget(refName),
      _ => const UnknownTarget(),
    },
    createdOn: createdOn,
    duration: _seconds(durationInSeconds),
  );
}

extension PipelineStepDtoMapper on PipelineStepDto {
  PipelineStep toEntity() => PipelineStep(
    uuid: uuid,
    name: name ?? '',
    status: state.toStatus(),
    duration: _seconds(durationInSeconds),
  );
}

Duration? _seconds(int? seconds) =>
    seconds == null ? null : Duration(seconds: seconds);
