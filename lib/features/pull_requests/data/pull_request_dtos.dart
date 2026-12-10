import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/http/link_dtos.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pull_request_dtos.freezed.dart';
part 'pull_request_dtos.g.dart';

@freezed
abstract class UserRefDto with _$UserRefDto {
  const factory({
    required String uuid,
    required String displayName,
    AvatarLinksDto? links,
  }) = _UserRefDto;

  factory fromJson(Map<String, dynamic> json) => _$UserRefDtoFromJson(json);
}

@freezed
abstract class RepositoryNameDto with _$RepositoryNameDto {
  const factory({required String fullName}) = _RepositoryNameDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$RepositoryNameDtoFromJson(json);
}

@freezed
abstract class EndpointDto with _$EndpointDto {
  const factory({required RepositoryNameDto repository}) = _EndpointDto;

  factory fromJson(Map<String, dynamic> json) => _$EndpointDtoFromJson(json);
}

@freezed
abstract class ParticipantUserDto with _$ParticipantUserDto {
  const factory({
    required String uuid,
    String? displayName,
    AvatarLinksDto? links,
  }) = _ParticipantUserDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$ParticipantUserDtoFromJson(json);
}

@freezed
abstract class ParticipantDto with _$ParticipantDto {
  const factory({required ParticipantUserDto user, String? state}) =
      _ParticipantDto;

  factory fromJson(Map<String, dynamic> json) => _$ParticipantDtoFromJson(json);
}

@freezed
abstract class BuildStatusDto with _$BuildStatusDto {
  const factory({required String state}) = _BuildStatusDto;

  factory fromJson(Map<String, dynamic> json) => _$BuildStatusDtoFromJson(json);
}

@freezed
abstract class BuildCheckDto with _$BuildCheckDto {
  const factory({
    required String state,
    String? name,
    String? key,
    String? url,
  }) = _BuildCheckDto;

  factory fromJson(Map<String, dynamic> json) => _$BuildCheckDtoFromJson(json);
}

@freezed
abstract class PullRequestSummaryDto with _$PullRequestSummaryDto {
  const factory({
    required int id,
    required String title,
    required DateTime updatedOn,
    required UserRefDto author,
    required EndpointDto destination,
    @Default([]) List<ParticipantDto> participants,
  }) = _PullRequestSummaryDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$PullRequestSummaryDtoFromJson(json);
}

const pullRequestSummaryFields =
    'next,values.id,values.title,values.updated_on,'
    'values.author.uuid,values.author.display_name,'
    'values.author.links.avatar.href,'
    'values.destination.repository.full_name';

const pullRequestReviewFields =
    '$pullRequestSummaryFields,'
    'values.participants.user.uuid,values.participants.state,'
    'values.participants.user.display_name,'
    'values.participants.user.links.avatar.href';

ReviewState reviewStateFromApi(String? state) => switch (state) {
  'approved' => ReviewState.approved,
  'changes_requested' => ReviewState.changesRequested,
  _ => ReviewState.none,
};

extension ParticipantDtoMapper on ParticipantDto {
  Participant toEntity() => Participant(
    user: UserRef(
      uuid: user.uuid,
      displayName: user.displayName ?? '',
      avatar: user.links?.avatarUri,
    ),
    state: reviewStateFromApi(state),
  );
}

const buildStatusFields = 'values.state';

extension BuildStatusDtoMapper on BuildStatusDto {
  BuildStatus toEntity() => switch (state) {
    'SUCCESSFUL' => BuildStatus.successful,
    'FAILED' => BuildStatus.failed,
    'INPROGRESS' => BuildStatus.inProgress,
    'STOPPED' => BuildStatus.stopped,
    _ => BuildStatus.none,
  };
}

const buildCheckFields = 'values.state,values.name,values.key,values.url';

final _pipelineResult = RegExp(r'/results/(\d+)');

extension BuildCheckDtoMapper on BuildCheckDto {
  BuildCheck toEntity() => BuildCheck(
    name: name ?? key ?? '',
    status: BuildStatusDto(state: state).toEntity(),
    pipelineNumber: switch (_pipelineResult.firstMatch(url ?? '')) {
      final match? => int.parse(match.group(1)!),
      null => null,
    },
  );
}

extension UserRefDtoMapper on UserRefDto {
  UserRef toEntity() =>
      UserRef(uuid: uuid, displayName: displayName, avatar: links?.avatarUri);
}

extension PullRequestSummaryDtoMapper on PullRequestSummaryDto {
  PullRequestSummary toEntity() => PullRequestSummary(
    repository: RepositoryRef.parse(destination.repository.fullName),
    id: id,
    title: title,
    author: author.toEntity(),
    updatedOn: updatedOn,
    participants: [for (final p in participants) p.toEntity()],
  );
}
