import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final Expando<bool> _shown = Expando();

void Function(AsyncValue<void>?, AsyncValue<void>) showFailuresOf(
  BuildContext context,
) => (_, next) {
  if (next is! AsyncError<void> || (_shown[next] ?? false)) return;
  _shown[next] = true;
  showFailure(context, next.error);
};

void showFailure(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failureMessage(
            AppLocalizations.of(context),
            error,
            now: currentTime(context),
          ),
        ),
      ),
    );
