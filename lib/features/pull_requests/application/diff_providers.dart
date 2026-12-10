import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/application/serial_pull_request_action.dart';
import 'package:bitpocket/features/pull_requests/data/pull_requests_data_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/diff.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

final FutureProviderFamily<List<DiffFile>, DiffSource> diffstatProvider =
    FutureProvider.autoDispose.family<List<DiffFile>, DiffSource>(
      (ref, source) =>
          ref.watch(pullRequestRepositoryProvider).diffstat(source),
    );

final FutureProviderFamily<FileDiff, (DiffSource, String)> fileDiffProvider =
    FutureProvider.autoDispose.family<FileDiff, (DiffSource, String)>(
      (ref, file) =>
          ref.watch(pullRequestRepositoryProvider).fileDiff(file.$1, file.$2),
    );

final FutureProviderFamily<List<CommentThread>, PullRequestKey>
commentThreadsProvider = FutureProvider.autoDispose
    .family<List<CommentThread>, PullRequestKey>((ref, pullRequest) async {
      final sourceCommit = await ref.watch(
        pullRequestDetailProvider(pullRequest)
            .selectAsync((detail) => detail.sourceCommit),
      );
      final comments = await ref
          .watch(pullRequestRepositoryProvider)
          .comments(pullRequest);
      return buildThreads([
        for (final comment in comments)
          if (!comment.isDeleted) comment,
      ], currentSource: sourceCommit);
    });

final ProviderFamily<Map<String, List<CommentThread>>, PullRequestKey>
inlineThreadsProvider = Provider.autoDispose
    .family<Map<String, List<CommentThread>>, PullRequestKey>(
      (ref, pullRequest) => inlineThreadsByPath(
        ref.watch(commentThreadsProvider(pullRequest)).value ?? const [],
      ),
    );

final AsyncNotifierProviderFamily<CommentActions, void, PullRequestKey>
commentActionsProvider = AsyncNotifierProvider.autoDispose
    .family<CommentActions, void, PullRequestKey>(CommentActions.new);

class CommentActions extends AsyncNotifier<void> with SerialPullRequestAction {
  new(this.pullRequest);

  @override
  final PullRequestKey pullRequest;

  @override
  void build() {}

  Future<void> add(String text, {InlineAnchor? inline, int? parentId}) =>
      runAction(
        (repository) => repository.addComment(
          pullRequest,
          text: text.trim(),
          inline: inline,
          parentId: parentId,
        ),
      );

  Future<void> resolve(CommentThread thread) =>
      runAction((r) => r.resolveThread(pullRequest, thread.root.id));

  Future<void> unresolve(CommentThread thread) =>
      runAction((r) => r.unresolveThread(pullRequest, thread.root.id));

  @override
  void onSucceeded() => ref
    ..invalidate(commentThreadsProvider(pullRequest))
    ..invalidate(pullRequestActivityProvider(pullRequest));
}
