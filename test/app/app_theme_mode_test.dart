import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

void main() {
  Future<ThemeData> themeWith(
    WidgetTester tester,
    Brightness system, {
    String? chosen,
  }) async {
    tester.platformDispatcher.platformBrightnessTestValue = system;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await AppHarness.pump(
      tester,
      storedSession: testSession,
      preferences: {'app.theme': ?chosen},
    );
    return Theme.of(tester.element(find.byType(NavigationBar)));
  }

  for (final (chosen, system, expected) in [
    ('dark', Brightness.light, Brightness.dark),
    ('light', Brightness.dark, Brightness.light),
    ('system', Brightness.dark, Brightness.dark),
    ('sepia', Brightness.dark, Brightness.dark),
  ]) {
    testWidgets('is ${expected.name} when the stored choice is "$chosen" and '
        'the system is ${system.name}', (tester) async {
      final theme = await themeWith(tester, system, chosen: chosen);

      expect(theme.brightness, expected);
    });
  }

  testWidgets('uses a light Material 3 theme when the system is light', (
    tester,
  ) async {
    final theme = await themeWith(tester, Brightness.light);

    expect(theme.useMaterial3, isTrue);
    expect(theme.brightness, Brightness.light);
  });

  testWidgets('switches to dark when the system is dark', (tester) async {
    final theme = await themeWith(tester, Brightness.dark);

    expect(theme.brightness, Brightness.dark);
  });
}
