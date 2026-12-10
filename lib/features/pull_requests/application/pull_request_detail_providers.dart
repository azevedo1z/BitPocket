import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/application/serial_pull_request_action.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_change.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_repository.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

typedef _Action = Future<void> Function(PullRequestRepository repository);

final FutureProviderFamily<PullRequestDetail, PullRequestKey>
pullRequestDetailProvider = FutureProvider.autoDispose
    .family<PullRequestDetail, PullRequestKey>(
      (ref, pullRequest) =>
          ref.watch(pullRequestRepositoryProvider).detail(pullRequest),
    );

final FutureProviderFamily<List<ActivityEntry>, PullRequestKey>
pullRequestActivityProvider = FutureProvider.autoDispose
    .family<List<ActivityEntry>, PullRequestKey>(
      (ref, pullRequest) =>
          ref.watch(pullRequestRepositoryProvider).activity(pullRequest),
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

final ProviderFamily<bool, PullRequestKey> pullRequestBusyProvider = Provider
    .autoDispose
    .family<bool, PullRequestKey>((ref, pullRequest) {
      final isActing = ref.watch(
        pullRequestActionsProvider(pullRequest).select((a) => a.isLoading),
      );
      final isReloading = ref.watch(
        pullRequestDetailProvider(pullRequest).select((d) => d.isLoading),
      );
      return isActing || isReloading;
    });

class PullRequestActions extends AsyncNotifier<void>
    with SerialPullRequestAction {
  new(this.pullRequest);

  @override
  final PullRequestKey pullRequest;

  @override
  void build() {}

  Future<void> approve() => _review(
    ReviewState.approved,
    (repository) => repository.approve(pullRequest),
  );

  Future<void> unapprove() => _review(
    ReviewState.none,
    (repository) => repository.unapprove(pullRequest),
  );

  Future<void> requestChanges() => _review(
    ReviewState.changesRequested,
    (repository) => repository.requestChanges(pullRequest),
  );

  Future<void> removeChangeRequest() => _review(
    ReviewState.none,
    (repository) => repository.removeChangeRequest(pullRequest),
  );

  Future<void> decline() =>
      _close((repository) => repository.decline(pullRequest));

  Future<void> merge(MergeStrategy strategy) =>
      _close((repository) => repository.merge(pullRequest, strategy));

  Future<void> _review(ReviewState state, _Action action) {
    final me = ref.read(sessionProvider).value?.account;
    return _run(action, [
      if (me != null)
        ReviewChanged(
          pullRequest: pullRequest,
          user: UserRef(uuid: me.uuid, displayName: me.displayName),
          state: state,
        ),
    ]);
  }

  Future<void> _close(_Action action) =>
      _run(action, [PullRequestClosed(pullRequest: pullRequest)]);

  Future<void> _run(_Action action, List<PullRequestChange> changes) async {
    final published = ref.read(pullRequestChangesProvider.notifier);
    if (await runAction(action)) changes.forEach(published.publish);
  }

  @override
  void onSucceeded() => ref
    ..invalidate(pullRequestDetailProvider(pullRequest))
    ..invalidate(pullRequestActivityProvider(pullRequest));
}
