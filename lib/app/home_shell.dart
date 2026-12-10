import 'dart:async';

import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/features/inbox/application/inbox_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The four top-level destinations with the bottom navigation bar (U2).
class HomeShell extends ConsumerStatefulWidget {
  const new({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  static const _inboxIndex = 0;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Leaving the app while on the Inbox counts as having seen it (D-7).
    _lifecycle = AppLifecycleListener(onHide: _markInboxSeenIfShown);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _markInboxSeenIfShown() {
    if (widget.shell.currentIndex == _inboxIndex) {
      unawaited(ref.read(inboxControllerProvider.notifier).markSeen());
    }
  }

  void _select(int index) {
    if (index != widget.shell.currentIndex) _markInboxSeenIfShown();
    widget.shell.goBranch(
      index,
      // Tapping the current destination returns to its first screen.
      initialLocation: index == widget.shell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final newCount = ref.watch(inboxNewCountProvider);
    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: widget.shell.currentIndex,
        onDestinationSelected: _select,
        destinations: [
          NavigationDestination(
            icon: Badge.count(
              count: newCount,
              isLabelVisible: newCount > 0,
              child: const Icon(Icons.inbox_outlined),
            ),
            selectedIcon: Badge.count(
              count: newCount,
              isLabelVisible: newCount > 0,
              child: const Icon(Icons.inbox),
            ),
            label: l10n.navInbox,
          ),
          NavigationDestination(
            icon: const Icon(Icons.folder_outlined),
            selectedIcon: const Icon(Icons.folder),
            label: l10n.navRepositories,
          ),
          NavigationDestination(
            icon: const Icon(Icons.play_circle_outline),
            selectedIcon: const Icon(Icons.play_circle),
            label: l10n.navPipelines,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}
