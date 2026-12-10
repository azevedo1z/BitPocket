import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// A date and time in the device's locale and time zone (U4).
String formatDateTime(BuildContext context, DateTime value) =>
    DateFormat.yMMMd(_locale(context)).add_Hm().format(value.toLocal());

/// A duration as its two largest units: `45 s`, `3 min 12 s`, `1 h 5 min`.
String formatDuration(AppLocalizations l10n, Duration value) {
  final minutes = value.inMinutes.remainder(Duration.minutesPerHour);
  final seconds = value.inSeconds.remainder(Duration.secondsPerMinute);
  if (value.inHours > 0) return l10n.durationHours(value.inHours, minutes);
  if (minutes > 0) return l10n.durationMinutes(minutes, seconds);
  return l10n.durationSeconds(seconds);
}

String _locale(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag();
