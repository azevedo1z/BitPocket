import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';

abstract interface class PullRequestRepository {
  Future<List<PullRequestSummary>> openPullRequests(RepositoryRef repository);

  Future<List<PullRequestSummary>> reviewing(
    RepositoryRef repository, {
    required String userUuid,
  });

  Future<List<PullRequestSummary>> authoredBy(
    String workspace, {
    required String userUuid,
  });

  Future<BuildStatus> buildStatus(PullRequestKey pullRequest);

  Future<List<BuildCheck>> buildChecks(PullRequestKey pullRequest);

  Future<PullRequestDetail> detail(PullRequestKey pullRequest);

  Future<List<ActivityEntry>> activity(PullRequestKey pullRequest);

  Future<void> approve(PullRequestKey pullRequest);

  Future<void> unapprove(PullRequestKey pullRequest);

  Future<void> requestChanges(PullRequestKey pullRequest);

  Future<void> removeChangeRequest(PullRequestKey pullRequest);

  Future<void> decline(PullRequestKey pullRequest);

  Future<void> merge(PullRequestKey pullRequest, MergeStrategy strategy);

  Future<MergeOptions> mergeOptions(RepositoryRef repository, String branch);

  Future<List<DiffFile>> diffstat(DiffSource source);

  Future<FileDiff> fileDiff(DiffSource source, String path);

  Future<List<PullRequestComment>> comments(PullRequestKey pullRequest);

  Future<void> addComment(
    PullRequestKey pullRequest, {
    required String text,
    InlineAnchor? inline,
    int? parentId,
  });

  Future<void> resolveThread(PullRequestKey pullRequest, int commentId);

  Future<void> unresolveThread(PullRequestKey pullRequest, int commentId);
}
