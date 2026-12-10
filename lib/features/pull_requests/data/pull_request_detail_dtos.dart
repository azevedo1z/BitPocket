import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/data/pull_request_dtos.dart';
import 'package:bitpocket/features/pull_requests/domain/jira_issues.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pull_request_detail_dtos.freezed.dart';
part 'pull_request_detail_dtos.g.dart';

@freezed
abstract class BranchNameDto with _$BranchNameDto {
  const factory({required String name}) = _BranchNameDto;

  factory fromJson(Map<String, dynamic> json) => _$BranchNameDtoFromJson(json);
}

@freezed
abstract class DetailEndpointDto with _$DetailEndpointDto {
  const factory({
    required BranchNameDto branch,
    required CommitHashDto commit,
    RepositoryNameDto? repository,
  }) = _DetailEndpointDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$DetailEndpointDtoFromJson(json);
}

@freezed
abstract class CommitHashDto with _$CommitHashDto {
  const factory({required String hash}) = _CommitHashDto;

  factory fromJson(Map<String, dynamic> json) => _$CommitHashDtoFromJson(json);
}

@freezed
abstract class DetailParticipantDto with _$DetailParticipantDto {
  const factory({
    required UserRefDto user,
    required String role,
    String? state,
  }) = _DetailParticipantDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$DetailParticipantDtoFromJson(json);
}

@freezed
abstract class HtmlDto with _$HtmlDto {
  const factory({@Default('') String html}) = _HtmlDto;

  factory fromJson(Map<String, dynamic> json) => _$HtmlDtoFromJson(json);
}

@freezed
abstract class RenderedDto with _$RenderedDto {
  const factory({HtmlDto? title, HtmlDto? description}) = _RenderedDto;

  factory fromJson(Map<String, dynamic> json) => _$RenderedDtoFromJson(json);
}

@freezed
abstract class HrefDto with _$HrefDto {
  const factory({required String href}) = _HrefDto;

  factory fromJson(Map<String, dynamic> json) => _$HrefDtoFromJson(json);
}

@freezed
abstract class PullRequestLinksDto with _$PullRequestLinksDto {
  const factory({required HrefDto html}) = _PullRequestLinksDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$PullRequestLinksDtoFromJson(json);
}

/// `GET .../pullrequests/{id}` trimmed by [pullRequestDetailFields].
@freezed
abstract class PullRequestDetailDto with _$PullRequestDetailDto {
  const factory({
    required int id,
    required String title,
    required String state,
    required DateTime updatedOn,
    required UserRefDto author,
    required DetailEndpointDto source,
    required DetailEndpointDto destination,
    required PullRequestLinksDto links,
    @Default('') String description,
    @Default([]) List<DetailParticipantDto> participants,
    RenderedDto? rendered,
  }) = _PullRequestDetailDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$PullRequestDetailDtoFromJson(json);
}

const pullRequestDetailFields =
    'id,title,description,state,updated_on,'
    'author.uuid,author.display_name,'
    'source.branch.name,destination.branch.name,'
    'source.commit.hash,destination.commit.hash,'
    'destination.repository.full_name,'
    'participants.user.uuid,participants.user.display_name,'
    'participants.role,participants.state,'
    'links.html.href,rendered.title.html,rendered.description.html';

final _href = RegExp('href="([^"]+)"');

extension PullRequestDetailDtoMapper on PullRequestDetailDto {
  PullRequestDetail toEntity() {
    final html =
        '${rendered?.title?.html ?? ''}'
        '${rendered?.description?.html ?? ''}';
    final jiraLinks = [
      for (final match in _href.allMatches(html))
        ?Uri.tryParse(_unescape(match.group(1)!)),
    ];
    return PullRequestDetail(
      repository: RepositoryRef.parse(
        destination.repository?.fullName ?? (throw const FormatException()),
      ),
      id: id,
      title: title,
      description: description,
      state: switch (state) {
        'MERGED' => PullRequestState.merged,
        'DECLINED' => PullRequestState.declined,
        'SUPERSEDED' => PullRequestState.superseded,
        _ => PullRequestState.open,
      },
      author: author.toEntity(),
      sourceBranch: source.branch.name,
      destinationBranch: destination.branch.name,
      sourceCommit: source.commit.hash,
      destinationCommit: destination.commit.hash,
      updatedOn: updatedOn,
      reviewers: [
        // Listed reviewers, plus anyone who reviewed without being listed
        // (Bitbucket then reports the role PARTICIPANT with a state).
        for (final participant in participants)
          if (participant.role == 'REVIEWER' || participant.state != null)
            Reviewer(
              user: participant.user.toEntity(),
              state: reviewStateFromApi(participant.state),
            ),
      ],
      jiraIssues: jiraIssues([
        title,
        source.branch.name,
        description,
      ], jiraLinks),
      webUrl: Uri.parse(links.html.href),
    );
  }
}

String _unescape(String attribute) => attribute.replaceAll('&amp;', '&');

/// One item of `GET .../pullrequests/{id}/activity`: exactly one of the
/// fields is set.
@freezed
abstract class ActivityDto with _$ActivityDto {
  const factory({
    ActivityCommentDto? comment,
    ActivityUserEventDto? approval,
    @JsonKey(name: 'changes_requested') ActivityUserEventDto? changesRequested,
    ActivityUpdateDto? update,
  }) = _ActivityDto;

  factory fromJson(Map<String, dynamic> json) => _$ActivityDtoFromJson(json);
}

@freezed
abstract class NameDto with _$NameDto {
  const factory({required String displayName}) = _NameDto;

  factory fromJson(Map<String, dynamic> json) => _$NameDtoFromJson(json);
}

@freezed
abstract class RawContentDto with _$RawContentDto {
  const factory({@Default('') String raw}) = _RawContentDto;

  factory fromJson(Map<String, dynamic> json) => _$RawContentDtoFromJson(json);
}

@freezed
abstract class ActivityCommentDto with _$ActivityCommentDto {
  const factory({
    required NameDto user,
    required DateTime createdOn,
    required RawContentDto content,
  }) = _ActivityCommentDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$ActivityCommentDtoFromJson(json);
}

@freezed
abstract class ActivityUserEventDto with _$ActivityUserEventDto {
  const factory({required NameDto user, required DateTime date}) =
      _ActivityUserEventDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$ActivityUserEventDtoFromJson(json);
}

@freezed
abstract class ActivityUpdateDto with _$ActivityUpdateDto {
  const factory({required NameDto author, required DateTime date}) =
      _ActivityUpdateDto;

  factory fromJson(Map<String, dynamic> json) =>
      _$ActivityUpdateDtoFromJson(json);
}

const activityFields =
    'next,values.comment.user.display_name,values.comment.created_on,'
    'values.comment.content.raw,'
    'values.approval.user.display_name,values.approval.date,'
    'values.changes_requested.user.display_name,values.changes_requested.date,'
    'values.update.author.display_name,values.update.date';

extension ActivityDtoMapper on ActivityDto {
  /// Null for activity kinds the app does not show.
  ActivityEntry? toEntity() => switch (this) {
    ActivityDto(comment: final c?) => CommentActivity(
      c.user.displayName,
      c.createdOn,
      c.content.raw,
    ),
    ActivityDto(approval: final a?) => ApprovalActivity(
      a.user.displayName,
      a.date,
    ),
    ActivityDto(changesRequested: final r?) => ChangesRequestedActivity(
      r.user.displayName,
      r.date,
    ),
    ActivityDto(update: final u?) => UpdateActivity(
      u.author.displayName,
      u.date,
    ),
    _ => null,
  };
}

/// `GET .../refs/branches/{name}`: what the branch allows for merges.
@freezed
abstract class BranchMergeDto with _$BranchMergeDto {
  const factory({
    @Default([]) List<String> mergeStrategies,
    String? defaultMergeStrategy,
  }) = _BranchMergeDto;

  factory fromJson(Map<String, dynamic> json) => _$BranchMergeDtoFromJson(json);
}

extension BranchMergeDtoMapper on BranchMergeDto {
  MergeOptions toEntity() => MergeOptions(
    allowed: [
      for (final name in mergeStrategies) ?MergeStrategy.fromApiName(name),
    ],
    defaultStrategy: defaultMergeStrategy == null
        ? null
        : MergeStrategy.fromApiName(defaultMergeStrategy!),
  );
}

const branchMergeFields = 'merge_strategies,default_merge_strategy';
