import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/features/commits/data/commits_data_providers.dart';
import 'package:bitpocket/features/commits/domain/commit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// A history: a repository and a branch, or null for every branch.
typedef CommitHistoryKey = (RepositoryRef, String?);

/// The commits loaded so far and how loading the next part is going.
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

  /// Why the next part did not load; what is shown is kept.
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

/// A commit history read a page at a time, as the list is scrolled (D3: no
/// page is asked for before it is needed).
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

  /// Adds the next page. Ignored while one is loading or at the end.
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

/// Branches of a repository matching a search (empty for all).
final FutureProviderFamily<List<Branch>, (RepositoryRef, String)>
branchesProvider = FutureProvider.autoDispose
    .family<List<Branch>, (RepositoryRef, String)>(
      (ref, search) => ref
          .watch(commitRepositoryProvider)
          .branches(search.$1, query: search.$2),
    );
