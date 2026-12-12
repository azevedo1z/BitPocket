import 'package:bitpocket/core/theme/app_theme.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/theme/avatar_colors.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final (lighter, darker) = a.computeLuminance() > b.computeLuminance()
      ? (a.computeLuminance(), b.computeLuminance())
      : (b.computeLuminance(), a.computeLuminance());
  return (lighter + 0.05) / (darker + 0.05);
}

bool isNeutral(Color color) {
  final channels = [color.r, color.g, color.b];
  final spread =
      channels.reduce((a, b) => a > b ? a : b) -
      channels.reduce((a, b) => a < b ? a : b);
  return spread * 255 <= 4;
}

void main() {
  final themes = {'light': AppTheme.light, 'dark': AppTheme.dark};

  test('the light primary is the brand blue', () {
    expect(AppTheme.light.colorScheme.primary, AppTheme.brand);
  });

  test('the dark theme is dark', () {
    expect(AppTheme.dark.colorScheme.brightness, Brightness.dark);
  });

  for (final MapEntry(key: name, value: theme) in themes.entries) {
    group('$name theme', () {
      final scheme = theme.colorScheme;

      test('surfaces are neutral gray, not tinted by the brand', () {
        for (final surface in [
          scheme.surface,
          scheme.surfaceContainerLow,
          scheme.surfaceContainer,
          scheme.surfaceContainerHigh,
          scheme.surfaceContainerHighest,
          scheme.outlineVariant,
        ]) {
          expect(isNeutral(surface), isTrue, reason: '$surface');
        }
      });

      test('text reaches WCAG AA contrast (4.5:1)', () {
        for (final (text, background) in [
          (scheme.onSurface, scheme.surface),
          (scheme.onSurfaceVariant, scheme.surface),
          (scheme.onSurfaceVariant, scheme.surfaceContainerLow),
          (scheme.onSurfaceVariant, scheme.surfaceContainer),
          (scheme.onPrimary, scheme.primary),
          (scheme.primary, scheme.surface),
        ]) {
          expect(
            contrast(text, background),
            greaterThanOrEqualTo(4.5),
            reason: '$text on $background',
          );
        }
      });

      test('bars stay flat, keep their color on scroll and mark the '
          'selected tab', () {
        expect(theme.appBarTheme.scrolledUnderElevation, 0);
        expect(theme.appBarTheme.backgroundColor, scheme.surface);
        expect(theme.navigationBarTheme.height, 64);
        expect(theme.navigationBarTheme.backgroundColor, scheme.surface);
        expect(
          theme.navigationBarTheme.indicatorColor,
          scheme.secondaryContainer,
        );
      });

      test('cards, fields and buttons share one small radius', () {
        const shape = RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.small)),
        );
        expect(theme.cardTheme.shape, shape);
        expect(theme.searchBarTheme.shape?.resolve({}), shape);
        expect(theme.segmentedButtonTheme.style?.shape?.resolve({}), shape);
        expect(theme.filledButtonTheme.style?.shape?.resolve({}), shape);
        expect(theme.outlinedButtonTheme.style?.shape?.resolve({}), shape);
        expect(theme.textButtonTheme.style?.shape?.resolve({}), shape);
      });

      test('cards are flat fills, without a border or a shadow', () {
        expect(theme.cardTheme.elevation, 0);
        expect(theme.cardTheme.color, scheme.surfaceContainer);
        expect(
          (theme.cardTheme.shape! as RoundedRectangleBorder).side,
          BorderSide.none,
        );
      });
    });
  }

  test('status and avatar colors are fixed per brightness', () {
    expect(AppTheme.light.extension<StatusColors>(), StatusColors.light);
    expect(AppTheme.dark.extension<StatusColors>(), StatusColors.dark);
    expect(AppTheme.light.extension<AvatarColors>(), AvatarColors.light);
    expect(AppTheme.dark.extension<AvatarColors>(), AvatarColors.dark);
  });

  for (final MapEntry(key: name, value: palette) in {
    'light': AvatarColors.light,
    'dark': AvatarColors.dark,
  }.entries) {
    test('$name avatar initials reach WCAG AA contrast on their fill', () {
      for (final (background, foreground) in palette.pairs) {
        expect(
          contrast(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: '$foreground on $background',
        );
      }
    });
  }

  test('list rows are compact, buttons keep a full-size touch target', () {
    final theme = AppTheme.light;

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
