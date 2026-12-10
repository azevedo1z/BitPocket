import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/inbox/presentation/inbox_screen.dart';
import 'package:bitpocket/features/pipelines/presentation/pipelines_screen.dart';
import 'package:bitpocket/features/repositories/presentation/repositories_screen.dart';
import 'package:bitpocket/features/settings/presentation/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

enum HomeTab {
  inbox(
    path: InboxRoute.path,
    screen: InboxScreen(),
    icon: Icons.inbox_outlined,
    selectedIcon: Icons.inbox_rounded,
  ),
  repositories(
    path: RepositoriesRoute.path,
    screen: RepositoriesScreen(),
    icon: Icons.folder_outlined,
    selectedIcon: Icons.folder_rounded,
  ),
  pipelines(
    path: PipelinesRoute.path,
    screen: PipelinesScreen(),
    icon: Icons.play_circle_outline_rounded,
    selectedIcon: Icons.play_circle_rounded,
  ),
  settings(
    path: SettingsRoute.path,
    screen: SettingsScreen(),
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
  );

  new({
    required this.path,
    required this.screen,
    required this.icon,
    required this.selectedIcon,
  });

  final String path;
  final Widget screen;
  final IconData icon;
  final IconData selectedIcon;

  String label(AppLocalizations l10n) => switch (this) {
    inbox => l10n.navInbox,
    repositories => l10n.navRepositories,
    pipelines => l10n.navPipelines,
    settings => l10n.navSettings,
  };
}
