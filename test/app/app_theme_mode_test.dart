import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

void main() {
  Future<ThemeData> themeWith(
    WidgetTester tester,
    Brightness system, {
    Map<String, Object> preferences = const {},
  }) async {
    tester.platformDispatcher.platformBrightnessTestValue = system;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await AppHarness.pump(
      tester,
      storedSession: testSession,
      preferences: preferences,
    );
    return Theme.of(tester.element(find.byType(NavigationBar)));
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

  testWidgets('the stored theme choice wins over the system', (tester) async {
    final theme = await themeWith(
      tester,
      Brightness.light,
      preferences: {'app.theme': 'dark'},
    );

    expect(theme.brightness, Brightness.dark);
  });
}
