import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/domain/repository_ref.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:bitpocket/features/pull_requests/application/pull_request_detail_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/presentation/status_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class MergeDialog extends ConsumerStatefulWidget {
  const new({
    required this.branch,
    required this.pullRequestKey,
    required this.approvals,
    super.key,
  });

  final (RepositoryRef, String) branch;
  final PullRequestKey pullRequestKey;

  final int approvals;

  @override
  ConsumerState<MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends ConsumerState<MergeDialog> {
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
