import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:bitpocket/features/inbox/presentation/inbox_screen.dart';
import 'package:bitpocket/features/pipelines/presentation/pipelines_screen.dart';
import 'package:bitpocket/features/repositories/presentation/repositories_screen.dart';
import 'package:bitpocket/features/settings/presentation/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

Finder _destination(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('opens on the Inbox with four destinations', (tester) async {
    final app = await AppHarness.pump(tester, storedSession: testSession);

    expect(app.location, InboxRoute.path);
    expect(find.byType(InboxScreen), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    for (final label in ['Inbox', 'Repositories', 'Pipelines', 'Settings']) {
      expect(_destination(label), findsOneWidget);
    }
  });

  testWidgets('each destination opens its screen and keeps the bar', (
    tester,
  ) async {
    final app = await AppHarness.pump(tester, storedSession: testSession);
    final screens = {
      'Repositories': (RepositoriesScreen, RepositoriesRoute.path),
      'Pipelines': (PipelinesScreen, PipelinesRoute.path),
      'Settings': (SettingsScreen, SettingsRoute.path),
      'Inbox': (InboxScreen, InboxRoute.path),
    };

    for (final MapEntry(key: label, value: (screen, path)) in screens.entries) {
      await tester.tap(_destination(label));
      await tester.pumpAndSettle();

      expect(find.byType(screen), findsOneWidget, reason: label);
      expect(app.location, path);
      expect(find.byType(NavigationBar), findsOneWidget);
    }
  });

  testWidgets('labels the destinations in Brazilian Portuguese', (
    tester,
  ) async {
    await AppHarness.pump(
      tester,
      storedSession: testSession,
      locale: const Locale('pt', 'BR'),
    );

    expect(_destination('Caixa de entrada'), findsOneWidget);
    expect(_destination('Repositórios'), findsOneWidget);
    expect(_destination('Configurações'), findsOneWidget);
  });
}
