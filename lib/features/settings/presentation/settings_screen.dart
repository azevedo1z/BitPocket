import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/logging/logging_providers.dart';
import 'package:bitpocket/core/platform/app_info.dart';
import 'package:bitpocket/core/platform/text_file_sharer.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  static const _logFileName = 'bitpocket-log.txt';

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
              leading: Avatar(name: session.account.displayName),
              title: Text(session.account.displayName),
              subtitle: Text(session.credentials.email),
            ),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: Text(l10n.settingsLogout),
            onTap: () =>
                unawaited(ref.read(sessionProvider.notifier).signOut()),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.ios_share_rounded),
            title: Text(l10n.settingsExportLogs),
            onTap: () => unawaited(_exportLogs(context, ref)),
          ),
          ListTile(
            leading: const Icon(Icons.description_rounded),
            title: Text(l10n.settingsLicenses),
            onTap: () => showLicensePage(
              context: context,
              applicationName: l10n.appTitle,
              applicationVersion: version,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: Text(l10n.settingsVersion),
            subtitle: version == null ? null : Text(version),
          ),
        ],
      ),
    );
  }
}
