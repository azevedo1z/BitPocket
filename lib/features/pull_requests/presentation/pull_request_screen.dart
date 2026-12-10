import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/core/widgets/back_arrow.dart';
import 'package:bitpocket/core/widgets/failure_snack_bar.dart';
import 'package:bitpocket/core/widgets/inline_state.dart';
import 'package:bitpocket/core/widgets/markdown_text.dart';
import 'package:bitpocket/core/widgets/section_header.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_composer.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_thread_card.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_header.dart';
import 'package:bitpocket/features/pull_requests/presentation/status_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
        leading: const BackArrow(parent: InboxRoute()),
        title: Text(l10n.pullRequestNumber(route.id)),
        actions: [
          if (detail.value case final loaded? when loaded.isOpen)
            _TopActions(pullRequest: loaded, pullRequestKey: _key),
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

  Future<void> _showBuild(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final repository = pullRequest.repository;

    Future<void> openRun(int number) async {
      final runs = await ref.read(pipelineRunsProvider(repository).future);
      for (final run in runs) {
        if (run.buildNumber == number) {
          unawaited(
            router.push(PipelineRunRoute(repository, run.uuid).location),
          );
          return;
        }
      }
      messenger.showSnackBar(SnackBar(content: Text(l10n.pipelineNotFound)));
    }

    Future<void> guarded(Future<void> Function() action) async {
      try {
        await action();
      } on ApiFailure catch (failure) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(failureMessage(l10n, failure, now: DateTime.now())),
          ),
        );
      }
    }

    await guarded(() async {
      final checks = await ref.read(buildChecksProvider(pullRequestKey).future);
      if (checks case [BuildCheck(:final pipelineNumber?)]) {
        await openRun(pipelineNumber);
        return;
      }
      if (!context.mounted) return;
      final chosen = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final check in checks)
                ListTile(
                  leading: BuildStatusIcon(check.status),
                  title: Text(check.name),
                  trailing: check.pipelineNumber == null
                      ? null
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: switch (check.pipelineNumber) {
                    final number? => () => Navigator.of(context).pop(number),
                    null => null,
                  },
                ),
            ],
          ),
        ),
      );
      if (chosen != null) await openRun(chosen);
    });
  }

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
            PullRequestStateChip(pullRequest.state),
            if (buildStatus != BuildStatus.none)
              IconButton(
                onPressed: () => unawaited(_showBuild(context, ref)),
                icon: BuildStatusIcon(buildStatus),
              ),
          ],
        ),
        const SizedBox(height: Spacing.md),
        Row(
          children: [
            Avatar(
              name: pullRequest.author.displayName,
              image: pullRequest.author.avatar,
              size: 24,
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: ExcludeSemantics(
                child: Text(pullRequest.author.displayName),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        BranchPair(
          author: pullRequest.author.displayName,
          source: pullRequest.sourceBranch,
          destination: pullRequest.destinationBranch,
        ),
        const SizedBox(height: Spacing.md),
        FilesChangedRow(repository: pullRequest.repository, id: pullRequest.id),
        if (pullRequest.jiraIssues.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final issue in pullRequest.jiraIssues)
                ActionChip(
                  avatar: const Icon(Icons.task_alt_rounded),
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
        SectionHeader(l10n.reviewersTitle, inset: false),
        if (pullRequest.reviewers.isEmpty) Text(l10n.noReviewers),
        for (final reviewer in pullRequest.reviewers)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Avatar(
              name: reviewer.user.displayName,
              image: reviewer.user.avatar,
              size: 32,
            ),
            title: Text(reviewer.user.displayName),
            trailing: ReviewStateIcon.reviewer(reviewer.state),
          ),
        SectionHeader(l10n.commentsTitle, inset: false),
        _PullRequestComments(pullRequestKey),
        SectionHeader(l10n.activityTitle, inset: false),
        ...switch (activity) {
          AsyncData(:final value) => [
            for (final entry in value) _ActivityTile(entry),
          ],
          AsyncError(:final error) => [
            InlineError(
              error: error,
              onRetry: () =>
                  ref.invalidate(pullRequestActivityProvider(pullRequestKey)),
            ),
          ],
          _ => [const LinearProgressIndicator()],
        },
      ],
    );
  }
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
      subtitle: Text(formatRelativeTime(context, entry.date)),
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
    final busy =
        ref.watch(pullRequestActionsProvider(pullRequestKey)).isLoading ||
        ref.watch(pullRequestDetailProvider(pullRequestKey)).isLoading;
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
            child: approved
                ? FilledButton.tonal(
                    onPressed: busy
                        ? null
                        : () => unawaited(actions.unapprove()),
                    child: _label(l10n.reviewApprovedNotice),
                  )
                : FilledButton(
                    onPressed: busy ? null : () => unawaited(actions.approve()),
                    child: _label(l10n.approve),
                  ),
          ),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: changesRequested
                ? FilledButton.tonal(
                    onPressed: busy
                        ? null
                        : () => unawaited(actions.removeChangeRequest()),
                    child: _label(l10n.reviewChangesRequestedNotice),
                  )
                : OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => unawaited(actions.requestChanges()),
                    child: _label(l10n.requestChanges),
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
    );
  }

  static Widget _label(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));

  Future<void> _comment(BuildContext context, WidgetRef ref) async {
    final text = await showCommentComposer(
      context,
      title: AppLocalizations.of(context).commentOnPullRequest,
    );
    if (text != null) {
      await ref.read(commentActionsProvider(pullRequestKey).notifier).add(text);
    }
  }
}

class _TopActions extends ConsumerWidget {
  const new({required this.pullRequest, required this.pullRequestKey});

  final PullRequestDetail pullRequest;
  final PullRequestKey pullRequestKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final busy =
        ref.watch(pullRequestActionsProvider(pullRequestKey)).isLoading ||
        ref.watch(pullRequestDetailProvider(pullRequestKey)).isLoading;
    final actions = ref.read(
      pullRequestActionsProvider(pullRequestKey).notifier,
    );
    return PopupMenuButton<_MoreAction>(
      tooltip: l10n.moreActions,
      enabled: !busy,
      onSelected: (action) => unawaited(switch (action) {
        _MoreAction.decline => _confirmDecline(context, actions),
        _MoreAction.merge => _chooseMerge(context, actions),
      }),
      itemBuilder: (context) => [
        PopupMenuItem(value: _MoreAction.merge, child: Text(l10n.merge)),
        PopupMenuItem(value: _MoreAction.decline, child: Text(l10n.decline)),
      ],
    );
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
        pullRequestKey: pullRequestKey,
        approvals: pullRequest.reviewers
            .where((reviewer) => reviewer.state == ReviewState.approved)
            .length,
      ),
    );
    if (strategy != null) await actions.merge(strategy);
  }
}

enum _MoreAction { merge, decline }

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

class _MergeDialog extends ConsumerStatefulWidget {
  const new({
    required this.branch,
    required this.pullRequestKey,
    required this.approvals,
  });

  final (RepositoryRef, String) branch;
  final PullRequestKey pullRequestKey;

  final int approvals;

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

    final buildStatus =
        ref.watch(buildStatusProvider(widget.pullRequestKey)).value ??
        BuildStatus.none;
    final readiness = Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        children: [
          ExcludeSemantics(child: BuildStatusIcon(buildStatus)),
          if (buildStatus != BuildStatus.none)
            const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(
              '${_buildLabel(l10n, buildStatus)} · '
              '${l10n.mergeApprovals(widget.approvals)}',
            ),
          ),
        ],
      ),
    );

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
              readiness,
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

String _buildLabel(AppLocalizations l10n, BuildStatus status) =>
    switch (status) {
      BuildStatus.successful => l10n.buildSuccessful,
      BuildStatus.failed => l10n.buildFailed,
      BuildStatus.inProgress => l10n.buildInProgress,
      BuildStatus.stopped => l10n.buildStopped,
      BuildStatus.none => l10n.mergeNoBuilds,
    };

String mergeStrategyLabel(AppLocalizations l10n, MergeStrategy strategy) =>
    switch (strategy) {
      MergeStrategy.mergeCommit => l10n.mergeStrategyMergeCommit,
      MergeStrategy.squash => l10n.mergeStrategySquash,
      MergeStrategy.fastForward => l10n.mergeStrategyFastForward,
      MergeStrategy.squashFastForward => l10n.mergeStrategySquashFastForward,
      MergeStrategy.rebaseFastForward => l10n.mergeStrategyRebaseFastForward,
      MergeStrategy.rebaseMerge => l10n.mergeStrategyRebaseMerge,
    };
