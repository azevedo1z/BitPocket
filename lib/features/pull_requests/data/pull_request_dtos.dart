import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pull_request_dtos.freezed.dart';
part 'pull_request_dtos.g.dart';

@freezed
abstract class UserRefDto with _$UserRefDto {
  const factory({required String uuid, required String displayName}) =
      _UserRefDto;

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
  const factory({required String uuid}) = _ParticipantUserDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$ParticipantUserDtoFromJson(json);
}

/// `state` is `approved`, `changes_requested` or null (Findings F5).
@freezed
abstract class ParticipantDto with _$ParticipantDto {
  const factory({required ParticipantUserDto user, String? state}) =
      _ParticipantDto;

  factory fromJson(Map<String, dynamic> json) => _$ParticipantDtoFromJson(json);
}

/// An item of a commit's or pull request's `statuses`.
@freezed
abstract class BuildStatusDto with _$BuildStatusDto {
  const factory({required String state}) = _BuildStatusDto;

  factory fromJson(Map<String, dynamic> json) => _$BuildStatusDtoFromJson(json);
}

/// A pull request in a list response, only the fields lists use.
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

/// The `fields` selector matching [PullRequestSummaryDto].
const pullRequestSummaryFields =
    'next,values.id,values.title,values.updated_on,'
    'values.author.uuid,values.author.display_name,'
    'values.destination.repository.full_name';

/// [pullRequestSummaryFields] plus the participants' review states.
const pullRequestReviewFields =
    '$pullRequestSummaryFields,'
    'values.participants.user.uuid,values.participants.state';

/// Maps a participant `state` (Findings F5) to [ReviewState].
ReviewState reviewStateFromApi(String? state) => switch (state) {
  'approved' => ReviewState.approved,
  'changes_requested' => ReviewState.changesRequested,
  _ => ReviewState.none,
};

extension ParticipantDtoMapper on ParticipantDto {
  Participant toEntity() =>
      Participant(userUuid: user.uuid, state: reviewStateFromApi(state));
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

extension UserRefDtoMapper on UserRefDto {
  UserRef toEntity() => UserRef(uuid: uuid, displayName: displayName);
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
