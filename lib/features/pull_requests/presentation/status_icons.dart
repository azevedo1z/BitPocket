import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:material_ui/material_ui.dart';

/// A review state; nothing when there is none. [ReviewStateIcon.mine]
/// speaks of the signed-in user, [ReviewStateIcon.reviewer] of anyone.
class ReviewStateIcon extends StatelessWidget {
  const new mine(this.state, {super.key}) : _ofUser = true;

  const new reviewer(this.state, {super.key}) : _ofUser = false;

  final ReviewState state;
  final bool _ofUser;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return switch (state) {
      ReviewState.approved => Icon(
        Icons.thumb_up_alt,
        color: colors.primary,
        semanticLabel: _ofUser ? l10n.reviewApproved : l10n.reviewerApproved,
      ),
      ReviewState.changesRequested => Icon(
        Icons.change_circle,
        color: colors.tertiary,
        semanticLabel: _ofUser
            ? l10n.reviewChangesRequested
            : l10n.reviewerChangesRequested,
      ),
      ReviewState.none => const SizedBox.shrink(),
    };
  }
}

/// The combined build status; nothing when there are no builds.
class BuildStatusIcon extends StatelessWidget {
  const new(this.status, {super.key});

  final BuildStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return switch (status) {
      BuildStatus.successful => Icon(
        Icons.check_circle,
        color: colors.primary,
        semanticLabel: l10n.buildSuccessful,
      ),
      BuildStatus.failed => Icon(
        Icons.cancel,
        color: colors.error,
        semanticLabel: l10n.buildFailed,
      ),
      BuildStatus.inProgress => Icon(
        Icons.pending,
        color: colors.secondary,
        semanticLabel: l10n.buildInProgress,
      ),
      BuildStatus.stopped => Icon(
        Icons.stop_circle,
        color: colors.outline,
        semanticLabel: l10n.buildStopped,
      ),
      BuildStatus.none => const SizedBox.shrink(),
    };
  }
}
