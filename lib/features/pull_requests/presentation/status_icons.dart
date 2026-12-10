import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:material_ui/material_ui.dart';

class ReviewStateIcon extends StatelessWidget {
  const new(this.state, {super.key});

  final ReviewState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = StatusColors.of(context);
    return switch (state) {
      ReviewState.approved => Icon(
        Icons.thumb_up_alt_rounded,
        color: colors.success,
        semanticLabel: l10n.reviewerApproved,
      ),
      ReviewState.changesRequested => Icon(
        Icons.change_circle_rounded,
        color: colors.warning,
        semanticLabel: l10n.reviewerChangesRequested,
      ),
      ReviewState.none => const SizedBox.shrink(),
    };
  }
}

String? buildStatusLabel(AppLocalizations l10n, BuildStatus status) =>
    switch (status) {
      BuildStatus.successful => l10n.buildSuccessful,
      BuildStatus.failed => l10n.buildFailed,
      BuildStatus.inProgress => l10n.buildInProgress,
      BuildStatus.stopped => l10n.buildStopped,
      BuildStatus.none => null,
    };

class BuildStatusIcon extends StatelessWidget {
  const new(this.status, {super.key});

  final BuildStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = StatusColors.of(context);
    final (icon, color) = switch (status) {
      BuildStatus.successful => (Icons.check_circle_rounded, colors.success),
      BuildStatus.failed => (Icons.cancel_rounded, colors.failure),
      BuildStatus.inProgress => (Icons.pending_rounded, colors.running),
      BuildStatus.stopped => (Icons.stop_circle_rounded, colors.warning),
      BuildStatus.none => (null, null),
    };
    if (icon == null) return const SizedBox.shrink();
    return Icon(
      icon,
      color: color,
      semanticLabel: buildStatusLabel(AppLocalizations.of(context), status),
    );
  }
}
