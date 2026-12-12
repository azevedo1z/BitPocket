import 'dart:async';

import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/core/widgets/property_rows.dart';
import 'package:bitpocket/features/pull_requests/application/diff_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/diff_source.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_detail.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class PullRequestStateLabel extends StatelessWidget {
  const new(this.state, {super.key});

  static const double _dotSize = 8;

  final PullRequestState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = StatusColors.of(context);
    final (label, color) = switch (state) {
      PullRequestState.open => (l10n.stateOpen, colors.neutral),
      PullRequestState.merged => (l10n.stateMerged, colors.merged),
      PullRequestState.declined => (l10n.stateDeclined, colors.failure),
      PullRequestState.superseded => (l10n.stateSuperseded, colors.neutral),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Spacing.sm,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: _dotSize),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

class BranchPair extends StatelessWidget {
  const new({
    required this.author,
    required this.source,
    required this.destination,
    super.key,
  });

  final String author;
  final String source;
  final String destination;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context)
        .pullRequestBranches(author, source, destination),
    child: ExcludeSemantics(
      child: Wrap(
        spacing: Spacing.sm,
        runSpacing: Spacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _BranchName(source),
          Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          _BranchName(destination),
        ],
      ),
    ),
  );
}

class _BranchName extends StatelessWidget {
  const new(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      name,
      style: theme.textTheme.bodySmall
          ?.merge(AppFonts.code)
          .copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
  }
}

class FilesChangedRow extends ConsumerWidget {
  const new(this.pullRequest, {super.key});

  final PullRequestKey pullRequest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final status = StatusColors.of(context);
    final files = ref
        .watch(diffstatProvider(DiffSource.pullRequest(pullRequest)))
        .value;
    final added = files?.fold(0, (sum, file) => sum + file.linesAdded);
    final removed = files?.fold(0, (sum, file) => sum + file.linesRemoved);
    return PropertyRow(
      label: l10n.filesChangedTitle,
      value: files == null
          ? const SizedBox.shrink()
          : Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: l10n.filesChangedCount(files.length)),
                  TextSpan(
                    text: '  +$added',
                    style: TextStyle(color: status.success),
                  ),
                  TextSpan(
                    text: '  \u2212$removed',
                    style: TextStyle(color: status.failure),
                  ),
                ],
              ),
              style: theme.textTheme.bodyMedium,
            ),
      onTap: () {
        final (repository, id) = pullRequest;
        unawaited(context.push(PullRequestDiffRoute(repository, id).location));
      },
    );
  }
}
