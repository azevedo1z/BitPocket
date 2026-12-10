import 'dart:async';

import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/logging/logging_providers.dart';
import 'package:bitpocket/core/platform/app_info.dart';
import 'package:bitpocket/core/platform/text_file_sharer.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/theme/theme_mode_provider.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/features/settings/application/account_avatar.dart';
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

  static String _themeLabel(AppLocalizations l10n, ThemeMode mode) =>
      switch (mode) {
        ThemeMode.system => l10n.themeSystem,
        ThemeMode.light => l10n.themeLight,
        ThemeMode.dark => l10n.themeDark,
      };

  Future<void> _chooseTheme(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final current = ref.read(themeModeProvider);
    final setting = ref.read(themeModeProvider.notifier);
    final chosen = await showDialog<ThemeMode>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.settingsTheme),
        children: [
          for (final mode in ThemeMode.values)
            ListTile(
              title: Text(_themeLabel(l10n, mode)),
              selected: mode == current,
              trailing: mode == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(mode),
            ),
        ],
      ),
    );
    if (chosen != null) await setting.choose(chosen);
  }

  Future<void> _logOut(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final session = ref.read(sessionProvider.notifier);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsLogoutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.settingsLogout),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await session.signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider).value;
    final version = ref.watch(appVersionProvider).value;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navSettings)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Spacing.lg),
        children: [
          if (session != null) ...[
            Center(
              child: Avatar(
                name: session.account.displayName,
                image: ref.watch(accountAvatarProvider).value,
                size: 72,
              ),
            ),
            const SizedBox(height: Spacing.md),
            Text(
              session.account.displayName,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            Text(
              session.credentials.email,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Spacing.xl),
          ],
          ListTile(
            title: Text(l10n.settingsTheme),
            trailing: Text(
              _themeLabel(l10n, ref.watch(themeModeProvider)),
              style: theme.textTheme.bodyMedium,
            ),
            onTap: () => unawaited(_chooseTheme(context, ref)),
          ),
          ListTile(
            title: Text(l10n.settingsExportLogs),
            onTap: () => unawaited(_exportLogs(context, ref)),
          ),
          ListTile(
            title: Text(l10n.settingsLicenses),
            onTap: () => showLicensePage(
              context: context,
              applicationName: l10n.appTitle,
              applicationVersion: version,
            ),
          ),
          ListTile(
            title: Text(l10n.settingsVersion),
            trailing: version == null
                ? null
                : Text(version, style: theme.textTheme.bodyMedium),
          ),
          ListTile(
            title: Text(l10n.settingsLogout),
            textColor: theme.colorScheme.error,
            onTap: () => unawaited(_logOut(context, ref)),
          ),
        ],
      ),
    );
  }
}
