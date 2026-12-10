import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Failures already shown. Two mounted screens can listen to the same
/// action (the pull request under its diff): the failure is one object, so
/// whoever hears it first shows it and the other stays quiet.
final Expando<bool> _shown = Expando();

/// A `ref.listen` callback for actions: shows the failure in a snack bar.
/// The messenger belongs to the app, so the snack bar is seen whichever
/// screen is on top.
void Function(AsyncValue<void>?, AsyncValue<void>) showFailuresOf(
  BuildContext context,
) => (_, next) {
  if (next is! AsyncError<void> || (_shown[next] ?? false)) return;
  _shown[next] = true;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        failureMessage(
          AppLocalizations.of(context),
          next.error,
          now: DateTime.now(),
        ),
      ),
    ),
  );
};
