import 'package:bitpocket/core/theme/app_theme.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final wallpaper = ColorScheme.fromSeed(seedColor: const Color(0xFFB3261E));

  test('without a wallpaper palette the scheme comes from the brand blue', () {
    final theme = AppTheme.light();

    expect(
      theme.colorScheme,
      ColorScheme.fromSeed(
        seedColor: AppTheme.brand,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ),
    );
  });

  test('the dark theme is dark', () {
    expect(AppTheme.dark().colorScheme.brightness, Brightness.dark);
  });

  test('a wallpaper palette replaces the brand scheme', () {
    expect(AppTheme.light(wallpaper: wallpaper).colorScheme, wallpaper);
  });

  test('status colors are fixed per brightness on the brand palette', () {
    expect(AppTheme.light().extension<StatusColors>(), StatusColors.light);
    expect(AppTheme.dark().extension<StatusColors>(), StatusColors.dark);
  });

  test('status colors lean towards a wallpaper palette', () {
    final status = AppTheme.light(wallpaper: wallpaper)
        .extension<StatusColors>();

    expect(status?.success, isNot(StatusColors.light.success));
  });

  test('list rows are compact, buttons keep a full-size touch target', () {
    final theme = AppTheme.light();

    expect(theme.listTileTheme.visualDensity, VisualDensity.compact);
    expect(theme.visualDensity, isNot(VisualDensity.compact));
    expect(
      theme.filledButtonTheme.style?.minimumSize?.resolve({}),
      const Size(64, 48),
    );
  });

  test('status colors interpolate between themes', () {
    final halfway = StatusColors.light.lerp(StatusColors.dark, 0.5);

    expect(
      halfway.success,
      Color.lerp(StatusColors.light.success, StatusColors.dark.success, 0.5),
    );
  });
}
