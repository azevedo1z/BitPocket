import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/platform/link_launcher.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/core/widgets/failure_snack_bar.dart';
import 'package:bitpocket/core/widgets/property_rows.dart';
import 'package:bitpocket/features/pipelines/application/pipelines_providers.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/jira_issues.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_key.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/pull_request_row_status.dart';
import 'package:bitpocket/features/pull_requests/presentation/status_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ChecksRow extends ConsumerWidget {
  const new(this.pullRequest, {required this.status, super.key});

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

class ReviewersRow extends ConsumerWidget {
  const new(this.reviewers, {super.key});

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

class JiraRow extends ConsumerWidget {
  const new(this.issues, {super.key});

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
