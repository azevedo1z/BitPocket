import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pipeline_dtos.freezed.dart';
part 'pipeline_dtos.g.dart';

/// A `{name: ...}` object: a state's result or stage, a trigger.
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

/// A branch or tag (`ref_type`, `ref_name`) or a pull request
/// (`pullrequest`, with its `source` branch).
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

/// A run: an item of `GET .../pipelines`, or `GET .../pipelines/{uuid}`.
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

/// An item of `GET .../pipelines/{uuid}/steps`.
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
  PipelineStatus toStatus() => PipelineStatus.from(
    state: this?.name,
    result: this?.result?.name,
    stage: this?.stage?.name,
  );
}

extension PipelineRunDtoMapper on PipelineRunDto {
  PipelineRun toEntity(RepositoryRef repository) => PipelineRun(
    repository: repository,
    uuid: uuid,
    buildNumber: buildNumber,
    status: state.toStatus(),
    trigger: PipelineTrigger.from(trigger?.name),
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
