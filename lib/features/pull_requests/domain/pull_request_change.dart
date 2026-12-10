import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';

/// Something the user just did to a pull request, so lists already on
/// screen can follow without being reloaded.
sealed class PullRequestChange {
  const new({required this.repository, required this.id});

  final RepositoryRef repository;
  final int id;

  bool isAbout(PullRequestSummary pullRequest) =>
      pullRequest.key == (repository, id);
}

/// [userUuid] approved, requested changes, or withdrew either.
final class ReviewChanged extends PullRequestChange {
  const new({
    required super.repository,
    required super.id,
    required this.userUuid,
    required this.state,
  });

  final String userUuid;
  final ReviewState state;
}

/// Merged or declined: the pull request is no longer open.
final class PullRequestClosed extends PullRequestChange {
  const new({required super.repository, required super.id});
}
