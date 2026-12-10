import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';

abstract interface class PullRequestRepository {
  /// Open pull requests of [repository], most recently updated first.
  Future<List<PullRequestSummary>> openPullRequests(RepositoryRef repository);

  /// Open pull requests of [repository] with [userUuid] as a reviewer,
  /// including review states.
  Future<List<PullRequestSummary>> reviewing(
    RepositoryRef repository, {
    required String userUuid,
  });

  /// Open pull requests authored by [userUuid] in [workspace], including
  /// review states.
  Future<List<PullRequestSummary>> authoredBy(
    String workspace, {
    required String userUuid,
  });

  /// The combined build status of pull request [id] (one request).
  Future<BuildStatus> buildStatus(RepositoryRef repository, int id);

  Future<PullRequestDetail> detail(RepositoryRef repository, int id);

  /// The latest activity, newest first (first page only).
  Future<List<ActivityEntry>> activity(RepositoryRef repository, int id);

  Future<void> approve(RepositoryRef repository, int id);

  Future<void> unapprove(RepositoryRef repository, int id);

  Future<void> requestChanges(RepositoryRef repository, int id);

  Future<void> removeChangeRequest(RepositoryRef repository, int id);

  Future<void> decline(RepositoryRef repository, int id);

  Future<void> merge(RepositoryRef repository, int id, MergeStrategy strategy);

  /// The merge strategies the destination [branch] allows (one request).
  Future<MergeOptions> mergeOptions(RepositoryRef repository, String branch);

  /// The changed files, without their content (S3).
  Future<List<DiffFile>> diffstat(DiffSource source);

  /// One file's diff, fetched only when the file is shown (S3, DD07).
  Future<FileDiff> fileDiff(DiffSource source, String path);

  /// Every comment of the pull request, PR-level and inline.
  Future<List<PullRequestComment>> comments(RepositoryRef repository, int id);

  /// Adds a comment: PR-level, on a line ([inline]) or a reply ([parentId]).
  Future<void> addComment(
    RepositoryRef repository,
    int id, {
    required String text,
    InlineAnchor? inline,
    int? parentId,
  });

  Future<void> resolveThread(RepositoryRef repository, int id, int commentId);

  Future<void> unresolveThread(RepositoryRef repository, int id, int commentId);
}
