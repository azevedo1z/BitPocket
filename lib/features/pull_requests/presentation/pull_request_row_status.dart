import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/features/pull_requests/application/pull_requests_providers.dart';
import 'package:bitpocket/features/pull_requests/domain/build_status.dart';
import 'package:bitpocket/features/pull_requests/domain/pull_request_summary.dart';
import 'package:bitpocket/features/pull_requests/presentation/status_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PullRequestRowStatus extends ConsumerWidget {
  const new(this.pullRequest, {super.key});

  final PullRequestSummary pullRequest;

  @override
  Widget build(BuildContext context, WidgetRef ref) => pullRequest.hasReviews
      ? PullRequestReviews(pullRequest)
      : BuildStatusIcon(
          ref.watch(buildStatusProvider(pullRequest.key)).value ??
              BuildStatus.none,
        );
}

class PullRequestReviews extends ConsumerWidget {
  const new(this.pullRequest, {super.key});

  final PullRequestSummary pullRequest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(
      sessionProvider.select((session) => session.value?.account.uuid),
    );
    return ReviewerFacepile(pullRequest.reviewsWith(first: me), me: me);
  }
}

class ReviewerFacepile extends StatelessWidget {
  const new(this.participants, {required this.me, super.key});

  static const _shown = 3;

  final List<Participant> participants;
  final String? me;

  @override
  Widget build(BuildContext context) {
    if (participants.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final hidden = participants.length - _shown;
    return Semantics(
      label: [
        for (final participant in participants)
          _spoken(l10n, participant, isMine: participant.userUuid == me),
      ].join(', '),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Spacing.xs,
          children: [
            for (final participant in participants.take(_shown))
              _ReviewAvatar(participant),
            if (hidden > 0)
              Text('+$hidden', style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }

  static String _spoken(
    AppLocalizations l10n,
    Participant participant, {
    required bool isMine,
  }) {
    final name = participant.user.displayName;
    return switch ((participant.state, isMine)) {
      (ReviewState.approved, true) => l10n.reviewApproved,
      (ReviewState.changesRequested, true) => l10n.reviewChangesRequested,
      (ReviewState.approved, false) => '$name: ${l10n.reviewerApproved}',
      (ReviewState.changesRequested, false) =>
        '$name: ${l10n.reviewerChangesRequested}',
      (ReviewState.none, _) => name,
    };
  }
}

class _ReviewAvatar extends StatelessWidget {
  const new(this.review);

  final Participant review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = StatusColors.of(context);
    final approved = review.state == ReviewState.approved;
    final avatar = Avatar(
      name: review.user.displayName,
      image: review.user.avatar,
      size: 22,
    );
    if (!review.hasReviewed) return avatar;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        PositionedDirectional(
          top: -3,
          end: -3,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: approved ? status.success : status.warning,
              shape: BoxShape.circle,
              border: Border.all(color: theme.colorScheme.surface, width: 1.5),
            ),
            child: Icon(
              approved ? Icons.check_rounded : Icons.remove_rounded,
              size: 9,
              color: theme.colorScheme.surface,
            ),
          ),
        ),
      ],
    );
  }
}
