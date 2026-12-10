import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/logging/logging_providers.dart';
import 'package:bitpocket/core/platform/app_info.dart';
import 'package:bitpocket/core/platform/text_file_sharer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The account, logging out, and what helps when something goes wrong: the
/// app's log, its licenses and its version (DD18).
class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  static const _logFileName = 'bitpocket-log.txt';

  /// The log is redacted line by line as it is written, so what leaves the
  /// phone here never held a token or an email (E7).
  Future<void> _exportLogs(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).settingsExportFailed;
    try {
      await ref
          .read(textFileSharerProvider)
          .share(
            fileName: _logFileName,
            text: ref.read(appLoggerProvider).lines.join('\n'),
          );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider).value;
    final version = ref.watch(appVersionProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navSettings)),
      body: ListView(
        children: [
          if (session != null)
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(session.account.displayName),
              subtitle: Text(session.credentials.email),
            ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l10n.settingsLogout),
            onTap: () =>
                unawaited(ref.read(sessionProvider.notifier).signOut()),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: Text(l10n.settingsExportLogs),
            subtitle: Text(l10n.settingsExportLogsHint),
            onTap: () => unawaited(_exportLogs(context, ref)),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.settingsLicenses),
            onTap: () => showLicensePage(
              context: context,
              applicationName: l10n.appTitle,
              applicationVersion: version,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.settingsVersion),
            subtitle: version == null ? null : Text(version),
          ),
        ],
      ),
    );
  }
}
