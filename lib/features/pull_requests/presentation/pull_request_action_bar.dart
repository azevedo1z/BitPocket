import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_composer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PullRequestActionBar extends ConsumerWidget {
  const new({
    required this.pullRequest,
    required this.pullRequestKey,
    super.key,
  });

  final PullRequestDetail pullRequest;
  final PullRequestKey pullRequestKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final busy = ref.watch(pullRequestBusyProvider(pullRequestKey));
    final commenting = ref
        .watch(commentActionsProvider(pullRequestKey))
        .isLoading;
    final actions = ref.read(
      pullRequestActionsProvider(pullRequestKey).notifier,
    );
    final me = ref.watch(
      sessionProvider.select((session) => session.value?.account.uuid),
    );
    final myReview = me == null
        ? ReviewState.none
        : pullRequest.reviewers.reviewStateOf(me);
    final approved = myReview == ReviewState.approved;
    final changesRequested = myReview == ReviewState.changesRequested;

    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.screenEdge,
            vertical: Spacing.md,
          ),
          child: Row(
            spacing: Spacing.sm,
            children: [
              Expanded(
                child: OverflowBar(
                  spacing: Spacing.sm,
                  overflowSpacing: Spacing.sm,
                  children: [
                    if (approved)
                      FilledButton.tonal(
                        style: _compact,
                        onPressed: busy
                            ? null
                            : () => unawaited(actions.unapprove()),
                        child: Text(l10n.reviewApprovedNotice),
                      )
                    else
                      FilledButton(
                        style: _compact,
                        onPressed: busy
                            ? null
                            : () => unawaited(actions.approve()),
                        child: Text(l10n.approve),
                      ),
                    if (changesRequested)
                      FilledButton.tonal(
                        style: _compact,
                        onPressed: busy
                            ? null
                            : () => unawaited(actions.removeChangeRequest()),
                        child: Text(l10n.reviewChangesRequestedNotice),
                      )
                    else
                      OutlinedButton(
                        style: _compact,
                        onPressed: busy
                            ? null
                            : () => unawaited(actions.requestChanges()),
                        child: Text(l10n.requestChanges),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.comment,
                icon: const Icon(Icons.add_comment_rounded),
                onPressed: busy || commenting
                    ? null
                    : () => unawaited(_comment(context, ref)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _compact = ButtonStyle(
    padding: WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: Spacing.lg),
    ),
  );

  Future<void> _comment(BuildContext context, WidgetRef ref) async {
    final comments = ref.read(commentActionsProvider(pullRequestKey).notifier);
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context).commentOnPullRequest,
    );
    if (text != null) await comments.add(text);
  }
}
