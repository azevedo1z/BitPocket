import 'dart:async';

import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/async_value_view.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:bitpocket/core/widgets/notice_card.dart';
import 'package:bitpocket/features/inbox/application/inbox_controller.dart';
import 'package:bitpocket/features/inbox/domain/inbox.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_row_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class InboxScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final inbox = ref.watch(inboxControllerProvider);
    final controller = ref.read(inboxControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navInbox)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.screenEdge,
              0,
              Spacing.screenEdge,
              Spacing.sm,
            ),
            child: SegmentedButton<InboxFilter>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: InboxFilter.reviewing,
                  label: Text(l10n.inboxReviewing),
                ),
                ButtonSegment(
                  value: InboxFilter.mine,
                  label: Text(l10n.inboxMine),
                ),
              ],
              selected: {inbox.filter},
              onSelectionChanged: (selected) =>
                  controller.select(selected.single),
            ),
          ),
          Expanded(
            child: AsyncValueView(
              value: inbox.current,
              onRetry: () => unawaited(controller.refresh()),
              isEmpty: (snapshot) =>
                  snapshot.isComplete &&
                  snapshot.items.isEmpty &&
                  !snapshot.hasFailures &&
                  !snapshot.pinnedOnly,
              empty: RefreshIndicator(
                onRefresh: controller.refresh,
                child: _ScrollableEmpty(
                  EmptyView(
                    message: switch (inbox.filter) {
                      InboxFilter.reviewing => l10n.inboxReviewingEmpty,
                      InboxFilter.mine => l10n.inboxMineEmpty,
                    },
                  ),
                ),
              ),
              data: _InboxList.new,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScrollableEmpty extends StatelessWidget {
  const new(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(height: constraints.maxHeight, child: child),
    ),
  );
}

class _InboxList extends ConsumerWidget {
  const new(this.snapshot);

  final InboxSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(inboxControllerProvider.notifier);
    final lastSeen = ref.watch(inboxLastSeenProvider);
    final header = [
      if (!snapshot.isComplete) const LinearProgressIndicator(),
      if (snapshot.pinnedOnly)
        NoticeCard(l10n.inboxPinnedOnly(reviewingRepositoryCap)),
      if (snapshot.hasFailures)
        NoticeCard(
          l10n.loadFailures(snapshot.failureLabels.join(', ')),
          action: TextButton(
            onPressed: () => unawaited(controller.retryFailures()),
            child: Text(l10n.retry),
          ),
        ),
    ];
    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: header.length + snapshot.items.length,
        itemBuilder: (context, index) => index < header.length
            ? header[index]
            : InboxTile(
                pullRequest: snapshot.items[index - header.length],
                isNew: isNew(snapshot.items[index - header.length], lastSeen),
              ),
      ),
    );
  }
}

class InboxTile extends ConsumerWidget {
  const new({required this.pullRequest, required this.isNew, super.key});

  static const double _unreadInset = 12;

  final PullRequestSummary pullRequest;
  final bool isNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: Stack(
        alignment: AlignmentDirectional.centerStart,
        clipBehavior: Clip.none,
        children: [
          Avatar(
            name: pullRequest.author.displayName,
            image: pullRequest.author.avatar,
          ),
          if (isNew)
            PositionedDirectional(
              start: -_unreadInset,
              child: Semantics(
                label: l10n.inboxNewItem,
                child: const _UnreadDot(),
              ),
            ),
        ],
      ),
      onTap: () {
        unawaited(ref.read(inboxControllerProvider.notifier).markSeen());
        unawaited(
          context.push(
            PullRequestRoute(pullRequest.repository, pullRequest.id).location,
          ),
        );
      },
      title: Text(
        pullRequest.title,
        style: isNew ? const TextStyle(fontWeight: FontWeight.w600) : null,
      ),
      subtitle: Semantics(
        label: l10n.inboxItemSpokenSummary(
          pullRequest.repository.fullName,
          pullRequest.id,
          pullRequest.author.displayName,
        ),
        child: ExcludeSemantics(
          child: MetaLine([
            IdText(pullRequest.repository.fullName),
            IdText(l10n.pullRequestNumber(pullRequest.id)),
          ]),
        ),
      ),
      trailing: PullRequestRowStatus(pullRequest),
    );
  }
}

class _UnreadDot extends StatelessWidget {
  const new();

  static const double _size = 7;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      shape: BoxShape.circle,
    ),
    child: const SizedBox.square(dimension: _size),
  );
}
