import 'dart:async';

import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/inline_state.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_composer.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_thread_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PullRequestComments extends ConsumerWidget {
  const new(this.pullRequestKey, {super.key});

  final PullRequestKey pullRequestKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final busy = ref.watch(commentActionsProvider(pullRequestKey)).isLoading;
    return switch (ref.watch(commentThreadsProvider(pullRequestKey))) {
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: switch (generalThreads(value)) {
          [] => [Text(l10n.noComments)],
          final general => [
            for (final thread in general)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
                child: CommentThreadView(
                  thread: thread,
                  busy: busy,
                  onReply: () => unawaited(_reply(context, ref, thread)),
                ),
              ),
          ],
        },
      ),
      AsyncError(:final error) => InlineError(
        error: error,
        onRetry: () => ref.invalidate(commentThreadsProvider(pullRequestKey)),
      ),
      _ => const LinearProgressIndicator(),
    };
  }

  Future<void> _reply(
    BuildContext context,
    WidgetRef ref,
    CommentThread thread,
  ) async {
    final comments = ref.read(commentActionsProvider(pullRequestKey).notifier);
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context).replyTo(thread.root.author),
    );
    if (text != null) await comments.add(text, parentId: thread.root.id);
  }
}
