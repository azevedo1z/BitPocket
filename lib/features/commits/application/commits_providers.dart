import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/commits/data/commits_data_providers.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

typedef CommitHistoryKey = (RepositoryRef, String?);

typedef CommitKey = (RepositoryRef, String);

typedef BranchSearchKey = (RepositoryRef, String);

final class CommitHistory {
  const new({
    required this.commits,
    this.next,
    this.isLoadingMore = false,
    this.moreFailure,
  });

  final List<Commit> commits;
  final String? next;
  final bool isLoadingMore;

  final Object? moreFailure;

  bool get hasMore => next != null;
}

final AsyncNotifierProviderFamily<
  CommitHistoryController,
  CommitHistory,
  CommitHistoryKey
>
commitHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<CommitHistoryController, CommitHistory, CommitHistoryKey>(
      CommitHistoryController.new,
    );

class CommitHistoryController extends AsyncNotifier<CommitHistory> {
  new(this.history);

  final CommitHistoryKey history;

  @override
  Future<CommitHistory> build() async {
    final (repository, branch) = history;
    final page = await ref
        .watch(commitRepositoryProvider)
        .commits(repository, branch: branch);
    return CommitHistory(commits: page.commits, next: page.next);
  }

  Future<void> loadMore() async {
    final shown = state.value;
    final next = shown?.next;
    if (shown == null || next == null || shown.isLoadingMore) return;
    final loading = CommitHistory(
      commits: shown.commits,
      next: next,
      isLoadingMore: true,
    );
    state = AsyncData(loading);
    final (repository, _) = history;
    final result = await AsyncValue.guard(
      () => ref.read(commitRepositoryProvider).commits(repository, next: next),
    );
    if (!ref.mounted || !identical(state.value, loading)) return;
    state = AsyncData(switch (result) {
      AsyncData(value: final page) => CommitHistory(
        commits: [...shown.commits, ...page.commits],
        next: page.next,
      ),
      _ => CommitHistory(
        commits: shown.commits,
        next: next,
        moreFailure: result.error,
      ),
    });
  }
}

final FutureProviderFamily<Commit, CommitKey> commitProvider = FutureProvider
    .autoDispose
    .family<Commit, CommitKey>((ref, commit) {
      final (repository, hash) = commit;
      return ref.watch(commitRepositoryProvider).commit(repository, hash);
    });

final FutureProviderFamily<List<Branch>, BranchSearchKey> branchesProvider =
    FutureProvider.autoDispose.family<List<Branch>, BranchSearchKey>((
      ref,
      search,
    ) {
      final (repository, query) = search;
      return ref
          .watch(commitRepositoryProvider)
          .branches(repository, query: query);
    });
