import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:material_ui/material_ui.dart';

class ReviewStateIcon extends StatelessWidget {
  const new mine(this.state, {super.key}) : _ofUser = true;

  const new reviewer(this.state, {super.key}) : _ofUser = false;

  final ReviewState state;
  final bool _ofUser;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = StatusColors.of(context);
    return switch (state) {
      ReviewState.approved => Icon(
        Icons.thumb_up_alt_rounded,
        color: colors.success,
        semanticLabel: _ofUser ? l10n.reviewApproved : l10n.reviewerApproved,
      ),
      ReviewState.changesRequested => Icon(
        Icons.change_circle_rounded,
        color: colors.warning,
        semanticLabel: _ofUser
            ? l10n.reviewChangesRequested
            : l10n.reviewerChangesRequested,
      ),
      ReviewState.none => const SizedBox.shrink(),
    };
  }
}

class BuildStatusIcon extends StatelessWidget {
  const new(this.status, {super.key});

  final BuildStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = StatusColors.of(context);
    return switch (status) {
      BuildStatus.successful => Icon(
        Icons.check_circle_rounded,
        color: colors.success,
        semanticLabel: l10n.buildSuccessful,
      ),
      BuildStatus.failed => Icon(
        Icons.cancel_rounded,
        color: colors.failure,
        semanticLabel: l10n.buildFailed,
      ),
      BuildStatus.inProgress => Icon(
        Icons.pending_rounded,
        color: colors.running,
        semanticLabel: l10n.buildInProgress,
      ),
      BuildStatus.stopped => Icon(
        Icons.stop_circle_rounded,
        color: colors.warning,
        semanticLabel: l10n.buildStopped,
      ),
      BuildStatus.none => const SizedBox.shrink(),
    };
  }
}
