import 'package:bitpocket/core/http/http_providers.dart';
import 'package:bitpocket/features/pull_requests/data/bitbucket_pull_request_repository.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final pullRequestRepositoryProvider = Provider<PullRequestRepository>(
  (ref) => BitbucketPullRequestRepository(
    ref.watch(pageIteratorProvider),
    ref.watch(requestCoordinatorProvider),
  ),
);
