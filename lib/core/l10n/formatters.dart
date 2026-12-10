import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

String formatDateTime(BuildContext context, DateTime value) =>
    DateFormat.yMMMd(_locale(context)).add_Hm().format(value.toLocal());

String formatRelativeTime(BuildContext context, DateTime value) {
  final l10n = AppLocalizations.of(context);
  final now = ProviderScope.containerOf(context).read(clockProvider)();
  final age = now.difference(value);
  if (age.inMinutes < 1) return l10n.relativeNow;
  if (age.inHours < 1) return l10n.relativeMinutes(age.inMinutes);
  if (age.inDays < 1) return l10n.relativeHours(age.inHours);
  if (age.inDays < DateTime.daysPerWeek) return l10n.relativeDays(age.inDays);
  return DateFormat.yMMMd(_locale(context)).format(value.toLocal());
}

String formatDuration(AppLocalizations l10n, Duration value) {
  final minutes = value.inMinutes.remainder(Duration.minutesPerHour);
  final seconds = value.inSeconds.remainder(Duration.secondsPerMinute);
  if (value.inHours > 0) return l10n.durationHours(value.inHours, minutes);
  if (minutes > 0) return l10n.durationMinutes(minutes, seconds);
  return l10n.durationSeconds(seconds);
}

String _locale(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag();
