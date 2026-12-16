import 'package:bitpocket/core/async/settled.dart';
import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/core/widgets/back_arrow.dart';
import 'package:bitpocket/core/widgets/failure_snack_bar.dart';
import 'package:bitpocket/core/widgets/inline_state.dart';
import 'package:bitpocket/core/widgets/markdown_text.dart';
import 'package:bitpocket/core/widgets/property_rows.dart';
import 'package:bitpocket/core/widgets/section_header.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_action_bar.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_comments.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_header.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_more_menu.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_properties.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
            PullRequestMoreMenu(pullRequest: loaded, pullRequestKey: _key),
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
        final loaded? when loaded.isOpen => PullRequestActionBar(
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
                ChecksRow(pullRequestKey, status: buildStatus),
              ReviewersRow(pullRequest.reviewers),
              if (pullRequest.jiraIssues.isNotEmpty)
                JiraRow(pullRequest.jiraIssues),
            ]);
          },
        ),
        if (pullRequest.description.isNotEmpty) ...[
          const SizedBox(height: Spacing.lg),
          SelectionArea(child: MarkdownText(pullRequest.description)),
        ],
        SectionHeader(l10n.commentsTitle, inset: false),
        PullRequestComments(pullRequestKey),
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
