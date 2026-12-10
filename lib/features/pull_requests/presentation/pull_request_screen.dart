import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/failure_snack_bar.dart';
import 'package:bitpocket/core/widgets/markdown_text.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_composer.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_thread_card.dart';
import 'package:bitpocket/features/pull_requests/presentation/status_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A pull request's detail with the review actions in a bottom bar.
class PullRequestScreen extends ConsumerWidget {
  const new({required this.route, super.key});

  final PullRequestRoute route;

  PullRequestKey get _key => (route.repository, route.id);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(pullRequestDetailProvider(_key));
    ref
      ..listen(commentActionsProvider(_key), showFailuresOf(context))
      ..listen(pullRequestActionsProvider(_key), showFailuresOf(context));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.pullRequestNumber(route.id)),
        actions: [
          IconButton(
            tooltip: l10n.viewChanges,
            icon: const Icon(Icons.difference),
            onPressed: () => unawaited(
              context.push(
                PullRequestDiffRoute(route.repository, route.id).location,
              ),
            ),
          ),
          if (detail.value case final loaded?)
            IconButton(
              tooltip: l10n.openInBrowser,
              icon: const Icon(Icons.open_in_browser),
              onPressed: () =>
                  unawaited(ref.read(linkLauncherProvider).open(loaded.webUrl)),
            ),
        ],
      ),
      body: AsyncValueView(
        value: detail,
        onRetry: () => ref.invalidate(pullRequestDetailProvider(_key)),
        data: (loaded) => RefreshIndicator(
          onRefresh: () {
            ref
              ..invalidate(pullRequestActivityProvider(_key))
              ..invalidate(buildStatusProvider(_key));
            return ref.refresh(pullRequestDetailProvider(_key).future).settled;
          },
          child: _DetailBody(pullRequest: loaded, pullRequestKey: _key),
        ),
      ),
      bottomNavigationBar: switch (detail.value) {
        final loaded? when loaded.isOpen => _ActionBar(
          pullRequest: loaded,
          pullRequestKey: _key,
        ),
        _ => null,
      },
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const new({required this.pullRequest, required this.pullRequestKey});

  final PullRequestDetail pullRequest;
  final PullRequestKey pullRequestKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final buildStatus =
        ref.watch(buildStatusProvider(pullRequestKey)).value ??
        BuildStatus.none;
    final activity = ref.watch(pullRequestActivityProvider(pullRequestKey));

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(pullRequest.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Chip(label: Text(_stateLabel(l10n, pullRequest.state))),
            BuildStatusIcon(buildStatus),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n.pullRequestBranches(
            pullRequest.author.displayName,
            pullRequest.sourceBranch,
            pullRequest.destinationBranch,
          ),
        ),
        if (pullRequest.jiraIssues.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final issue in pullRequest.jiraIssues)
                ActionChip(
                  avatar: const Icon(Icons.task_alt),
                  label: Text(issue.key),
                  onPressed: switch (issue.url) {
                    final url? => () => unawaited(
                      ref.read(linkLauncherProvider).open(url),
                    ),
                    null => null,
                  },
                ),
            ],
          ),
        ],
        if (pullRequest.description.isNotEmpty) ...[
          const SizedBox(height: 16),
          SelectionArea(child: MarkdownText(pullRequest.description)),
        ],
        _SectionTitle(l10n.reviewersTitle),
        if (pullRequest.reviewers.isEmpty) Text(l10n.noReviewers),
        for (final reviewer in pullRequest.reviewers)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(reviewer.user.displayName),
            trailing: ReviewStateIcon.reviewer(reviewer.state),
          ),
        _SectionTitle(l10n.commentsTitle),
        _PullRequestComments(pullRequestKey),
        _SectionTitle(l10n.activityTitle),
        ...switch (activity) {
          AsyncData(:final value) => [
            for (final entry in value) _ActivityTile(entry),
          ],
          AsyncError(:final error) => [
            Text(failureMessage(l10n, error, now: DateTime.now())),
          ],
          _ => [const LinearProgressIndicator()],
        },
      ],
    );
  }

  static String _stateLabel(AppLocalizations l10n, PullRequestState state) =>
      switch (state) {
        PullRequestState.open => l10n.stateOpen,
        PullRequestState.merged => l10n.stateMerged,
        PullRequestState.declined => l10n.stateDeclined,
        PullRequestState.superseded => l10n.stateSuperseded,
      };
}

class _SectionTitle extends StatelessWidget {
  const new(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 4),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _ActivityTile extends StatelessWidget {
  const new(this.entry);

  final ActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(switch (entry) {
        CommentActivity(:final actor) => l10n.activityCommented(actor),
        ApprovalActivity(:final actor) => l10n.activityApproved(actor),
        ChangesRequestedActivity(:final actor) => l10n.activityChangesRequested(
          actor,
        ),
        UpdateActivity(:final actor) => l10n.activityUpdated(actor),
      }),
      // The comment text itself is in the Comments section.
      subtitle: Text(formatDateTime(context, entry.date)),
    );
  }
}

class _ActionBar extends ConsumerWidget {
  const new({required this.pullRequest, required this.pullRequestKey});

  final PullRequestDetail pullRequest;
  final PullRequestKey pullRequestKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Until the detail has reloaded after an action, the labels are those
    // from before it: the bar waits.
    final busy =
        ref.watch(pullRequestActionsProvider(pullRequestKey)).isLoading ||
        ref.watch(pullRequestDetailProvider(pullRequestKey)).isLoading;
    // One comment action at a time: a second one would be dropped.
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
        : pullRequest.reviewStateOf(me);
    final approved = myReview == ReviewState.approved;
    final changesRequested = myReview == ReviewState.changesRequested;

    return BottomAppBar(
      child: Row(
        children: [
          Expanded(
            child: FilledButton.tonal(
              onPressed: busy
                  ? null
                  : () => unawaited(
                      approved ? actions.unapprove() : actions.approve(),
                    ),
              child: Text(approved ? l10n.unapprove : l10n.approve),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: busy
                  ? null
                  : () => unawaited(
                      changesRequested
                          ? actions.removeChangeRequest()
                          : actions.requestChanges(),
                    ),
              child: Text(
                changesRequested
                    ? l10n.removeChangeRequest
                    : l10n.requestChanges,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.comment,
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: busy || commenting
                ? null
                : () => unawaited(_comment(context, ref)),
          ),
          PopupMenuButton<_MoreAction>(
            tooltip: l10n.moreActions,
            enabled: !busy,
            onSelected: (action) => unawaited(switch (action) {
              _MoreAction.decline => _confirmDecline(context, actions),
              _MoreAction.merge => _chooseMerge(context, actions),
            }),
            itemBuilder: (context) => [
              PopupMenuItem(value: _MoreAction.merge, child: Text(l10n.merge)),
              PopupMenuItem(
                value: _MoreAction.decline,
                child: Text(l10n.decline),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _comment(BuildContext context, WidgetRef ref) async {
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context).commentOnPullRequest,
    );
    if (text != null) {
      await ref.read(commentActionsProvider(pullRequestKey).notifier).add(text);
    }
  }

  Future<void> _confirmDecline(
    BuildContext context,
    PullRequestActions actions,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.declineConfirmTitle),
        content: Text(pullRequest.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.decline),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await actions.decline();
  }

  Future<void> _chooseMerge(
    BuildContext context,
    PullRequestActions actions,
  ) async {
    final strategy = await showDialog<MergeStrategy>(
      context: context,
      builder: (context) => _MergeDialog(
        branch: (pullRequest.repository, pullRequest.destinationBranch),
      ),
    );
    if (strategy != null) await actions.merge(strategy);
  }
}

enum _MoreAction { merge, decline }

/// The pull request's own comments (not on a line), each with Reply.
class _PullRequestComments extends ConsumerWidget {
  const new(this.pullRequestKey);

  final PullRequestKey pullRequestKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final busy = ref.watch(commentActionsProvider(pullRequestKey)).isLoading;
    return switch (ref.watch(commentThreadsProvider(pullRequestKey))) {
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final thread in value)
            if (thread.inline == null)
              CommentThreadCard(
                thread: thread,
                busy: busy,
                onReply: () => unawaited(_reply(context, ref, thread)),
              ),
          if (!value.any((thread) => thread.inline == null))
            Text(l10n.noComments),
        ],
      ),
      AsyncError(:final error) => Text(
        failureMessage(l10n, error, now: DateTime.now()),
      ),
      _ => const LinearProgressIndicator(),
    };
  }

  Future<void> _reply(
    BuildContext context,
    WidgetRef ref,
    CommentThread thread,
  ) async {
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context).replyTo(thread.root.author),
    );
    if (text != null) {
      await ref
          .read(commentActionsProvider(pullRequestKey).notifier)
          .add(text, parentId: thread.root.id);
    }
  }
}

/// Asks which of the strategies the destination branch allows to use.
class _MergeDialog extends ConsumerStatefulWidget {
  const new({required this.branch});

  final (RepositoryRef, String) branch;

  @override
  ConsumerState<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends ConsumerState<_MergeDialog> {
  MergeStrategy? _selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = ref.watch(mergeOptionsProvider(widget.branch));
    final allowed = options.value?.allowed ?? const <MergeStrategy>[];
    final selected = _selected ?? options.value?.preselected;

    return AlertDialog(
      title: Text(l10n.mergeDialogTitle),
      content: switch (options) {
        AsyncData() when allowed.isEmpty => Text(l10n.mergeNoStrategies),
        AsyncData() => RadioGroup<MergeStrategy>(
          groupValue: selected,
          onChanged: (strategy) => setState(() => _selected = strategy),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final strategy in allowed)
                RadioListTile<MergeStrategy>(
                  value: strategy,
                  title: Text(mergeStrategyLabel(l10n, strategy)),
                ),
            ],
          ),
        ),
        AsyncError(:final error) => Text(
          failureMessage(l10n, error, now: DateTime.now()),
        ),
        _ => const LinearProgressIndicator(),
      },
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: selected == null
              ? null
              : () => Navigator.of(context).pop(selected),
          child: Text(l10n.merge),
        ),
      ],
    );
  }
}

String mergeStrategyLabel(AppLocalizations l10n, MergeStrategy strategy) =>
    switch (strategy) {
      MergeStrategy.mergeCommit => l10n.mergeStrategyMergeCommit,
      MergeStrategy.squash => l10n.mergeStrategySquash,
      MergeStrategy.fastForward => l10n.mergeStrategyFastForward,
      MergeStrategy.squashFastForward => l10n.mergeStrategySquashFastForward,
      MergeStrategy.rebaseFastForward => l10n.mergeStrategyRebaseFastForward,
      MergeStrategy.rebaseMerge => l10n.mergeStrategyRebaseMerge,
    };
