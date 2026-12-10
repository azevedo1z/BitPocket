import 'dart:async';

import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class PipelineStatusIcon extends StatelessWidget {
  const new(this.status, {super.key});

  final PipelineStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = StatusColors.of(context);
    final (icon, color, label) = switch (status) {
      PipelineStatus.successful => (
        Icons.check_circle_rounded,
        colors.success,
        l10n.pipelineSuccessful,
      ),
      PipelineStatus.failed => (
        Icons.cancel_rounded,
        colors.failure,
        l10n.pipelineFailed,
      ),
      PipelineStatus.running => (
        Icons.pending_rounded,
        colors.running,
        l10n.pipelineRunning,
      ),
      PipelineStatus.paused => (
        Icons.pause_circle_rounded,
        colors.warning,
        l10n.pipelinePaused,
      ),
      PipelineStatus.pending => (
        Icons.schedule_rounded,
        colors.running,
        l10n.pipelinePending,
      ),
      PipelineStatus.stopped => (
        Icons.stop_circle_rounded,
        colors.warning,
        l10n.pipelineStopped,
      ),
      PipelineStatus.notRun => (
        Icons.remove_circle_outline_rounded,
        colors.neutral,
        l10n.pipelineNotRun,
      ),
      PipelineStatus.unknown => (
        Icons.help_outline_rounded,
        colors.neutral,
        l10n.pipelineUnknownStatus,
      ),
    };
    return Icon(icon, color: color, semanticLabel: label);
  }
}

String pipelineTargetLabel(AppLocalizations l10n, PipelineTarget target) =>
    switch (target) {
      BranchTarget(:final name) || RefTarget(:final name) => name,
      PullRequestTarget(:final id) => l10n.pipelineTargetPullRequest(id),
      UnknownTarget() => l10n.pipelineTargetUnknown,
    };

String pipelineRunSummary(BuildContext context, PipelineRun run) {
  final l10n = AppLocalizations.of(context);
  final trigger = switch (run.trigger) {
    PipelineTrigger.push => l10n.pipelineTriggerPush,
    PipelineTrigger.manual => l10n.pipelineTriggerManual,
    PipelineTrigger.schedule => l10n.pipelineTriggerSchedule,
    PipelineTrigger.other => l10n.pipelineTriggerOther,
  };
  final date = formatRelativeTime(context, run.createdOn);
  return switch (run.duration) {
    final duration? => l10n.pipelineRunSubtitleWithDuration(
      trigger,
      date,
      formatDuration(l10n, duration),
    ),
    null => l10n.pipelineRunSubtitle(trigger, date),
  };
}

class PipelineRunTile extends StatelessWidget {
  const new({required this.run, this.showRepository = false, super.key});

  final PipelineRun run;

  final bool showRepository;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summary = Text(pipelineRunSummary(context, run));
    return ListTile(
      leading: PipelineStatusIcon(run.status),
      title: Text(
        l10n.pipelineRunTitle(
          run.buildNumber,
          pipelineTargetLabel(l10n, run.target),
        ),
      ),
      subtitle: showRepository
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(run.repository.fullName), summary],
            )
          : summary,
      isThreeLine: showRepository,
      onTap: () => unawaited(
        context.push(PipelineRunRoute(run.repository, run.uuid).location),
      ),
    );
  }
}
