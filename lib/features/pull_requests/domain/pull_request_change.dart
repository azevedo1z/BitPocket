import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';

sealed class PullRequestChange {
  const new({required this.repository, required this.id});

  final RepositoryRef repository;
  final int id;

  bool isAbout(PullRequestSummary pullRequest) =>
      pullRequest.key == (repository, id);
}

final class ReviewChanged extends PullRequestChange {
  const new({
    required super.repository,
    required super.id,
    required this.user,
    required this.state,
  });

  final UserRef user;
  final ReviewState state;
}

final class PullRequestClosed extends PullRequestChange {
  const new({required super.repository, required super.id});
}
