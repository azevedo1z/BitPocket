import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/application/serial_pull_request_action.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_change.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_repository.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

typedef _Action = Future<void> Function(
  PullRequestRepository,
  RepositoryRef,
  int,
);

typedef PullRequestKey = (RepositoryRef, int);

final FutureProviderFamily<PullRequestDetail, PullRequestKey>
pullRequestDetailProvider = FutureProvider.autoDispose
    .family<PullRequestDetail, PullRequestKey>(
      (ref, key) =>
          ref.watch(pullRequestRepositoryProvider).detail(key.$1, key.$2),
    );

final FutureProviderFamily<List<ActivityEntry>, PullRequestKey>
pullRequestActivityProvider = FutureProvider.autoDispose
    .family<List<ActivityEntry>, PullRequestKey>(
      (ref, key) =>
          ref.watch(pullRequestRepositoryProvider).activity(key.$1, key.$2),
    );

final FutureProviderFamily<MergeOptions, (RepositoryRef, String)>
mergeOptionsProvider = FutureProvider.autoDispose
    .family<MergeOptions, (RepositoryRef, String)>(
      (ref, branch) => ref
          .watch(pullRequestRepositoryProvider)
          .mergeOptions(branch.$1, branch.$2),
    );

final AsyncNotifierProviderFamily<PullRequestActions, void, PullRequestKey>
pullRequestActionsProvider = AsyncNotifierProvider.autoDispose
    .family<PullRequestActions, void, PullRequestKey>(PullRequestActions.new);

class PullRequestActions extends AsyncNotifier<void>
    with SerialPullRequestAction {
  new(this.pullRequest);

  @override
  final PullRequestKey pullRequest;

  @override
  void build() {}

  Future<bool> approve() =>
      _review(ReviewState.approved, (r, ref, id) => r.approve(ref, id));

  Future<bool> unapprove() =>
      _review(ReviewState.none, (r, ref, id) => r.unapprove(ref, id));

  Future<bool> requestChanges() => _review(
    ReviewState.changesRequested,
    (r, ref, id) => r.requestChanges(ref, id),
  );

  Future<bool> removeChangeRequest() =>
      _review(ReviewState.none, (r, ref, id) => r.removeChangeRequest(ref, id));

  Future<void> decline() => _close((r, ref, id) => r.decline(ref, id));

  Future<void> merge(MergeStrategy strategy) =>
      _close((r, ref, id) => r.merge(ref, id, strategy));

  Future<bool> _review(ReviewState state, _Action action) {
    final me = ref.read(sessionProvider).value?.account;
    final (repository, id) = pullRequest;
    return _run(action, [
      if (me != null)
        ReviewChanged(
          repository: repository,
          id: id,
          user: UserRef(uuid: me.uuid, displayName: me.displayName),
          state: state,
        ),
    ]);
  }

  Future<bool> _close(_Action action) {
    final (repository, id) = pullRequest;
    return _run(action, [PullRequestClosed(repository: repository, id: id)]);
  }

  Future<bool> _run(_Action action, List<PullRequestChange> changes) async {
    final published = ref.read(pullRequestChangesProvider.notifier);
    if (!await runAction(action)) return false;
    changes.forEach(published.publish);
    return true;
  }

  @override
  void onSucceeded() => ref
    ..invalidate(pullRequestDetailProvider(pullRequest))
    ..invalidate(pullRequestActivityProvider(pullRequest));
}
