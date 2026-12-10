import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';

sealed class PullRequestChange {
  const new({required this.pullRequest});

  final PullRequestKey pullRequest;

  bool isAbout(PullRequestSummary summary) => summary.key == pullRequest;
}

final class ReviewChanged extends PullRequestChange {
  const new({
    required super.pullRequest,
    required this.user,
    required this.state,
  });

  final UserRef user;
  final ReviewState state;
}

final class PullRequestClosed extends PullRequestChange {
  const new({required super.pullRequest});
}
