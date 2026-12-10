import 'dart:math';

import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';

/// The user-facing message for an error a screen received.
String failureMessage(
  AppLocalizations l10n,
  Object error, {
  required DateTime now,
}) => switch (error) {
  Unauthorized() => l10n.errorSessionExpired,
  MissingScope(:final requiredScopes) => l10n.errorMissingScopes(
    requiredScopes.join(', '),
  ),
  Forbidden() => l10n.errorForbidden,
  NotFound() => l10n.errorNotFound,
  // Bitbucket's own explanation (e.g. a merge conflict) is more useful than
  // a generic sentence; it is English only.
  Rejected(:final message) => message ?? l10n.errorRejected,
  RateLimited(:final retryAt) => l10n.errorRateLimited(
    minutesUntil(retryAt, now),
  ),
  Network() => l10n.errorNetwork,
  Server() => l10n.errorServer,
  _ => l10n.errorUnexpected,
};

/// Whole minutes left until [retryAt], at least 1.
int minutesUntil(DateTime retryAt, DateTime now) => max(
  1,
  (retryAt.difference(now).inSeconds / Duration.secondsPerMinute).ceil(),
);
