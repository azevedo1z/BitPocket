import 'package:bitpocket/core/storage/storage_providers.dart';
import 'package:bitpocket/core/theme/appearance.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<(ProviderContainer, SharedPreferences)> containerWith(
    Map<String, Object> stored,
  ) async {
    SharedPreferences.setMockInitialValues(stored);
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);
    return (container, preferences);
  }

  group('theme mode', () {
    test('follows the system until the user chooses', () async {
      final (container, _) = await containerWith({});

      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('restores the stored choice', () async {
      final (container, _) = await containerWith({'app.theme': 'dark'});

      expect(container.read(themeModeProvider), ThemeMode.dark);
    });

    test('ignores a stored value it does not know', () async {
      final (container, _) = await containerWith({'app.theme': 'sepia'});

      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('a choice applies at once and is stored for the device', () async {
      final (container, preferences) = await containerWith({});

      await container.read(themeModeProvider.notifier).select(ThemeMode.light);

      expect(container.read(themeModeProvider), ThemeMode.light);
      expect(preferences.getString('app.theme'), 'light');
    });
  });

  group('wallpaper colors', () {
    test('are off until the user turns them on', () async {
      final (container, _) = await containerWith({});

      expect(container.read(wallpaperColorsProvider), isFalse);
    });

    test('restore the stored choice', () async {
      final (container, _) = await containerWith({'app.wallpaperColors': true});

      expect(container.read(wallpaperColorsProvider), isTrue);
    });

    test('a choice applies at once and is stored for the device', () async {
      final (container, preferences) = await containerWith({});

      await container
          .read(wallpaperColorsProvider.notifier)
          .enable(enabled: true);

      expect(container.read(wallpaperColorsProvider), isTrue);
      expect(preferences.getBool('app.wallpaperColors'), isTrue);
    });
  });
}
