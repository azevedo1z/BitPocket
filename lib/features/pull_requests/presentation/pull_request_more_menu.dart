import 'dart:async';

import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/presentation/merge_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PullRequestMoreMenu extends ConsumerWidget {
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
      builder: (context) => MergeDialog(
        branch: (pullRequest.repository, pullRequest.destinationBranch),
        pullRequestKey: pullRequestKey,
        approvals: pullRequest.approvals,
      ),
    );
    if (strategy != null) await actions.merge(strategy);
  }
}

enum _MoreAction { merge, decline }
