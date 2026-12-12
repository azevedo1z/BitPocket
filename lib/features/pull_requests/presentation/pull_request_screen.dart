import 'dart:async';

import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/clock.dart';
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
import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:bitpocket/core/widgets/property_rows.dart';
import 'package:bitpocket/core/widgets/section_header.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:bitpocket/features/pull_requests/domain/jira_issues.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_composer.dart';
import 'package:bitpocket/features/pull_requests/presentation/comment_thread_card.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_header.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_row_status.dart';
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
              ..invalidate(commentThreadsProvider(_key))
              ..invalidate(buildChecksProvider(_key))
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
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final activity = ref.watch(pullRequestActivityProvider(pullRequestKey));

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(Spacing.screenEdge),
      children: [
        Text(pullRequest.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: Spacing.sm),
        Row(
          children: [
            PullRequestStateLabel(pullRequest.state),
            const SizedBox(width: Spacing.lg),
            Avatar(
              name: pullRequest.author.displayName,
              image: pullRequest.author.avatar,
              size: 20,
            ),
            const SizedBox(width: Spacing.sm),
            Flexible(
              child: ExcludeSemantics(
                child: Text(
                  pullRequest.author.displayName,
                  style: muted,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.xs),
        BranchPair(
          author: pullRequest.author.displayName,
          source: pullRequest.sourceBranch,
          destination: pullRequest.destinationBranch,
        ),
        const SizedBox(height: Spacing.lg),
        Consumer(
          builder: (context, ref, _) {
            final buildStatus = ref.watch(
              checkedBuildStatusProvider(pullRequestKey),
            );
            return PropertyRows([
              FilesChangedRow(pullRequestKey),
              if (buildStatus != BuildStatus.none)
                _ChecksRow(pullRequestKey, status: buildStatus),
              _ReviewersRow(pullRequest.reviewers),
              if (pullRequest.jiraIssues.isNotEmpty)
                _JiraRow(pullRequest.jiraIssues),
            ]);
          },
        ),
        if (pullRequest.description.isNotEmpty) ...[
          const SizedBox(height: Spacing.lg),
          SelectionArea(child: MarkdownText(pullRequest.description)),
        ],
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

class _ChecksRow extends ConsumerWidget {
  const new(this.pullRequest, {required this.status});

  final PullRequestKey pullRequest;
  final BuildStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PropertyRow(
      label: l10n.checksTitle,
      value: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Spacing.xs,
        children: [
          ExcludeSemantics(child: BuildStatusIcon(status)),
          Flexible(
            child: Text(
              buildStatusLabel(l10n, status) ?? '',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      onTap: () => unawaited(_showChecks(context, ref)),
    );
  }

  Future<void> _showChecks(BuildContext context, WidgetRef ref) async {
    final checks =
        ref.read(buildChecksProvider(pullRequest)).value ??
        const <BuildCheck>[];
    final buildNumber = switch (checks) {
      [BuildCheck(:final pipelineNumber?)] => pipelineNumber,
      _ => await _choosePipeline(context, checks),
    };
    if (buildNumber == null || !context.mounted) return;
    await _openRun(context, ref, buildNumber);
  }

  static Future<int?> _choosePipeline(
    BuildContext context,
    List<BuildCheck> checks,
  ) => showModalBottomSheet<int>(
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

  Future<void> _openRun(
    BuildContext context,
    WidgetRef ref,
    int buildNumber,
  ) async {
    final (repository, _) = pullRequest;
    try {
      final run = await ref.read(
        pipelineRunOfBuildProvider((repository, buildNumber)).future,
      );
      if (!context.mounted) return;
      if (run == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).pipelineNotFound),
          ),
        );
        return;
      }
      unawaited(context.push(PipelineRunRoute(repository, run.uuid).location));
    } on ApiFailure catch (failure) {
      if (context.mounted) showFailure(context, failure);
    }
  }
}

class _ReviewersRow extends ConsumerWidget {
  const new(this.reviewers);

  final List<Participant> reviewers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final me = ref.watch(
      sessionProvider.select((session) => session.value?.account.uuid),
    );
    if (reviewers.isEmpty) {
      return PropertyRow(
        label: l10n.reviewersTitle,
        value: Text(l10n.noReviewers),
      );
    }
    return PropertyRow(
      label: l10n.reviewersTitle,
      value: ReviewerFacepile([
        ...reviewers.where((reviewer) => reviewer.userUuid == me),
        ...reviewers.where((reviewer) => reviewer.userUuid != me),
      ], me: me),
      onTap: () => unawaited(_showReviewers(context)),
    );
  }

  Future<void> _showReviewers(BuildContext context) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final reviewer in reviewers)
            ListTile(
              leading: Avatar(
                name: reviewer.user.displayName,
                image: reviewer.user.avatar,
                size: 32,
              ),
              title: Text(reviewer.user.displayName),
              trailing: ReviewStateIcon(reviewer.state),
            ),
        ],
      ),
    ),
  );
}

class _JiraRow extends ConsumerWidget {
  const new(this.issues);

  final List<JiraIssue> issues;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PropertyRow(
    label: AppLocalizations.of(context).jiraTitle,
    value: Wrap(
      alignment: WrapAlignment.end,
      children: [
        for (final issue in issues)
          TextButton(
            onPressed: switch (issue.url) {
              final url? => () => unawaited(
                ref.read(linkLauncherProvider).open(url),
              ),
              null => null,
            },
            child: Text(issue.key),
          ),
      ],
    ),
  );
}

class _ActivityTile extends StatelessWidget {
  const new(this.entry);

  final ActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
      child: Row(
        spacing: Spacing.md,
        children: [
          Expanded(
            child: Text(switch (entry) {
              CommentActivity(:final actor) => l10n.activityCommented(actor),
              ApprovalActivity(:final actor) => l10n.activityApproved(actor),
              ChangesRequestedActivity(:final actor) =>
                l10n.activityChangesRequested(actor),
              UpdateActivity(:final actor) => l10n.activityUpdated(actor),
            }),
          ),
          Text(
            formatRelativeTime(context, entry.date),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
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

class _TopActions extends ConsumerWidget {
  const new({required this.pullRequest, required this.pullRequestKey});

  final PullRequestDetail pullRequest;
  final PullRequestKey pullRequestKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final busy = ref.watch(pullRequestBusyProvider(pullRequestKey));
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
        approvals: pullRequest.approvals,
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

    final buildStatus = ref.watch(
      checkedBuildStatusProvider(widget.pullRequestKey),
    );
    final readiness = Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        children: [
          ExcludeSemantics(child: BuildStatusIcon(buildStatus)),
          if (buildStatus != BuildStatus.none)
            const SizedBox(width: Spacing.sm),
          Expanded(
            child: MetaLine([
              Text(buildStatusLabel(l10n, buildStatus) ?? l10n.mergeNoBuilds),
              Text(l10n.mergeApprovals(widget.approvals)),
            ]),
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
                  title: Text(_mergeStrategyLabel(l10n, strategy)),
                ),
            ],
          ),
        ),
        AsyncError(:final error) => Text(
          failureMessage(l10n, error, now: currentTime(context)),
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

String _mergeStrategyLabel(AppLocalizations l10n, MergeStrategy strategy) =>
    switch (strategy) {
      MergeStrategy.mergeCommit => l10n.mergeStrategyMergeCommit,
      MergeStrategy.squash => l10n.mergeStrategySquash,
      MergeStrategy.fastForward => l10n.mergeStrategyFastForward,
      MergeStrategy.squashFastForward => l10n.mergeStrategySquashFastForward,
      MergeStrategy.rebaseFastForward => l10n.mergeStrategyRebaseFastForward,
      MergeStrategy.rebaseMerge => l10n.mergeStrategyRebaseMerge,
    };
