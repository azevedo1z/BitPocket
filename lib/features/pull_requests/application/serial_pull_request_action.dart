import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

mixin SerialPullRequestAction on AsyncNotifier<void> {
  PullRequestKey get pullRequest;

  void onSucceeded();

  Future<bool> runAction(
    Future<void> Function(PullRequestRepository repository) action,
  ) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () => action(ref.read(pullRequestRepositoryProvider)),
    );
    if (ref.mounted) {
      state = result;
      if (!result.hasError) onSucceeded();
    }
    return !result.hasError;
  }
}
