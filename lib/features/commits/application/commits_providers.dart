import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/commits/data/commits_data_providers.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

typedef CommitHistoryKey = (RepositoryRef, String?);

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
    state = AsyncData(
      CommitHistory(commits: shown.commits, next: next, isLoadingMore: true),
    );
    final result = await AsyncValue.guard(
      () => ref.read(commitRepositoryProvider).commits(history.$1, next: next),
    );
    if (!ref.mounted) return;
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

final FutureProviderFamily<Commit, (RepositoryRef, String)> commitProvider =
    FutureProvider.autoDispose.family<Commit, (RepositoryRef, String)>(
      (ref, commit) =>
          ref.watch(commitRepositoryProvider).commit(commit.$1, commit.$2),
    );

final FutureProviderFamily<List<Branch>, (RepositoryRef, String)>
branchesProvider = FutureProvider.autoDispose
    .family<List<Branch>, (RepositoryRef, String)>(
      (ref, search) => ref
          .watch(commitRepositoryProvider)
          .branches(search.$1, query: search.$2),
    );
