import 'dart:async';

import 'package:bitpocket/app/home_tab.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/features/inbox/application/inbox_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HomeShell extends ConsumerStatefulWidget {
  const new({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _markInboxSeenIfShown);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _markInboxSeenIfShown() {
    if (widget.shell.currentIndex == HomeTab.inbox.index) {
      unawaited(ref.read(inboxControllerProvider.notifier).markSeen());
    }
  }

  void _select(int index) {
    if (index != widget.shell.currentIndex) _markInboxSeenIfShown();
    widget.shell.goBranch(
      index,
      initialLocation: index == widget.shell.currentIndex,
    );
  }

  static Widget _icon(HomeTab tab, IconData icon, int newCount) =>
      tab == HomeTab.inbox
      ? Badge.count(
          count: newCount,
          isLabelVisible: newCount > 0,
          child: Icon(icon),
        )
      : Icon(icon);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final newCount = ref.watch(inboxNewCountProvider);
    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: widget.shell.currentIndex,
          onDestinationSelected: _select,
          destinations: [
            for (final tab in HomeTab.values)
              NavigationDestination(
                icon: _icon(tab, tab.icon, newCount),
                selectedIcon: _icon(tab, tab.selectedIcon, newCount),
                label: tab.label(l10n),
              ),
          ],
        ),
      ),
    );
  }
}
