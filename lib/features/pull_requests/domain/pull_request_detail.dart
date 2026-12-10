import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/jira_issues.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pull_request_detail.freezed.dart';

enum PullRequestState { open, merged, declined, superseded }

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
    required List<Participant> reviewers,
    required List<JiraIssue> jiraIssues,
  }) = _PullRequestDetail;

  const new _();

  bool get isOpen => state == PullRequestState.open;

  int get approvals => reviewers
      .where((reviewer) => reviewer.state == ReviewState.approved)
      .length;
}

sealed class ActivityEntry {
  const new(this.actor, this.date);

  final String actor;
  final DateTime date;
}

final class CommentActivity extends ActivityEntry {
  const new(super.actor, super.date);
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

enum MergeStrategy {
  mergeCommit,
  squash,
  fastForward,
  squashFastForward,
  rebaseFastForward,
  rebaseMerge,
}

final class MergeOptions {
  const new({required this.allowed, required this.defaultStrategy});

  final List<MergeStrategy> allowed;
  final MergeStrategy? defaultStrategy;

  MergeStrategy? get preselected => allowed.contains(defaultStrategy)
      ? defaultStrategy
      : (allowed.isEmpty ? null : allowed.first);
}
