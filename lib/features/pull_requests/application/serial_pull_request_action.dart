import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

mixin SerialPullRequestAction on AsyncNotifier<void> {
  (RepositoryRef, int) get pullRequest;

  void onSucceeded();

  Future<bool> runAction(
    Future<void> Function(PullRequestRepository, RepositoryRef, int) action,
  ) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();
    final (repository, id) = pullRequest;
    final result = await AsyncValue.guard(
      () => action(ref.read(pullRequestRepositoryProvider), repository, id),
    );
    if (ref.mounted) {
      state = result;
      if (!result.hasError) onSucceeded();
    }
    return !result.hasError;
  }
}
