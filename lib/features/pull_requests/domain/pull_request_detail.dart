import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/jira_issues.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pull_request_detail.freezed.dart';

enum PullRequestState { open, merged, declined, superseded }

@freezed
abstract class Reviewer with _$Reviewer {
  const factory({required UserRef user, required ReviewState state}) =
      _Reviewer;
}

@freezed
abstract class PullRequestDetail with _$PullRequestDetail {
  const factory({
    required RepositoryRef repository,
    required int id,
    required String title,
    required String description,
    required PullRequestState state,
    required UserRef author,
    required String sourceBranch,
    required String destinationBranch,
    required String sourceCommit,
    required String destinationCommit,
    required DateTime updatedOn,
    required List<Reviewer> reviewers,
    required List<JiraIssue> jiraIssues,
    required Uri webUrl,
  }) = _PullRequestDetail;

  const new _();

  bool get isOpen => state == PullRequestState.open;

  ReviewState reviewStateOf(String userUuid) {
    for (final reviewer in reviewers) {
      if (reviewer.user.uuid == userUuid) return reviewer.state;
    }
    return ReviewState.none;
  }
}

/// One line of a pull request's activity.
sealed class ActivityEntry {
  const new(this.actor, this.date);

  final String actor;
  final DateTime date;
}

final class CommentActivity extends ActivityEntry {
  const new(super.actor, super.date, this.text);

  final String text;
}

final class ApprovalActivity extends ActivityEntry {
  const new(super.actor, super.date);
}

final class ChangesRequestedActivity extends ActivityEntry {
  const new(super.actor, super.date);
}

final class UpdateActivity extends ActivityEntry {
  const new(super.actor, super.date);
}

/// Bitbucket's merge strategies (F5).
enum MergeStrategy {
  mergeCommit('merge_commit'),
  squash('squash'),
  fastForward('fast_forward'),
  squashFastForward('squash_fast_forward'),
  rebaseFastForward('rebase_fast_forward'),
  rebaseMerge('rebase_merge');

  new(this.apiName);

  final String apiName;

  static MergeStrategy? fromApiName(String name) {
    for (final strategy in values) {
      if (strategy.apiName == name) return strategy;
    }
    return null;
  }
}

/// What the destination branch allows, and its default.
final class MergeOptions {
  const new({required this.allowed, required this.defaultStrategy});

  final List<MergeStrategy> allowed;
  final MergeStrategy? defaultStrategy;

  /// The strategy to preselect: the default when it is allowed.
  MergeStrategy? get preselected => allowed.contains(defaultStrategy)
      ? defaultStrategy
      : (allowed.isEmpty ? null : allowed.first);
}
