import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

class InlineLoading extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(Spacing.lg),
    child: LinearProgressIndicator(),
  );
}

class InlineError extends StatelessWidget {
  const new({required this.error, required this.onRetry, super.key});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      title: Text(failureMessage(l10n, error, now: currentTime(context))),
      trailing: TextButton(onPressed: onRetry, child: Text(l10n.retry)),
    );
  }
}
