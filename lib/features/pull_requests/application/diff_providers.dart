import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/application/serial_pull_request_action.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

final FutureProviderFamily<List<DiffFile>, DiffSource> diffstatProvider =
    FutureProvider.autoDispose.family<List<DiffFile>, DiffSource>(
      (ref, source) =>
          ref.watch(pullRequestRepositoryProvider).diffstat(source),
    );

/// One file's diff: requested only while a file is expanded (DD07).
final FutureProviderFamily<FileDiff, (DiffSource, String)> fileDiffProvider =
    FutureProvider.autoDispose.family<FileDiff, (DiffSource, String)>(
      (ref, file) =>
          ref.watch(pullRequestRepositoryProvider).fileDiff(file.$1, file.$2),
    );

/// The pull request's comment threads, outdated ones marked against its
/// current commits. Deleted comments are left out.
final FutureProviderFamily<List<CommentThread>, PullRequestKey>
commentThreadsProvider = FutureProvider.autoDispose
    .family<List<CommentThread>, PullRequestKey>((ref, key) async {
      final detail = await ref.watch(pullRequestDetailProvider(key).future);
      final comments = await ref
          .watch(pullRequestRepositoryProvider)
          .comments(key.$1, key.$2);
      return buildThreads([
        for (final comment in comments)
          if (!comment.isDeleted) comment,
      ], currentSource: detail.sourceCommit);
    });

/// Inline threads by file path. A file's list keeps its identity until the
/// threads reload, so a file section rebuilds only then.
final ProviderFamily<Map<String, List<CommentThread>>, PullRequestKey>
inlineThreadsProvider = Provider.autoDispose
    .family<Map<String, List<CommentThread>>, PullRequestKey>(
      (ref, key) => inlineThreadsByPath(
        ref.watch(commentThreadsProvider(key)).value ?? const [],
      ),
    );

final AsyncNotifierProviderFamily<CommentActions, void, PullRequestKey>
commentActionsProvider = AsyncNotifierProvider.autoDispose
    .family<CommentActions, void, PullRequestKey>(CommentActions.new);

/// Adds comments and resolves threads (see [SerialPullRequestAction]).
class CommentActions extends AsyncNotifier<void> with SerialPullRequestAction {
  new(this.pullRequest);

  @override
  final PullRequestKey pullRequest;

  @override
  void build() {}

  Future<void> add(String text, {InlineAnchor? inline, int? parentId}) =>
      runAction(
        (repository, ref, id) => repository.addComment(
          ref,
          id,
          text: text.trim(),
          inline: inline,
          parentId: parentId,
        ),
      );

  Future<void> resolve(CommentThread thread) =>
      runAction((r, ref, id) => r.resolveThread(ref, id, thread.root.id));

  Future<void> unresolve(CommentThread thread) =>
      runAction((r, ref, id) => r.unresolveThread(ref, id, thread.root.id));

  @override
  void onSucceeded() => ref
    ..invalidate(commentThreadsProvider(pullRequest))
    ..invalidate(pullRequestActivityProvider(pullRequest));
}
