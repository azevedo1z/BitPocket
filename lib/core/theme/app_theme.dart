import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const brand = Color(0xFF2F6FDE);

  static const _buttonSize = Size(64, 48);

  static final ThemeData light = _build(_lightScheme, StatusColors.light);

  static final ThemeData dark = _build(_darkScheme, StatusColors.dark);

  static final ColorScheme _lightScheme = _seeded(Brightness.light).copyWith(
    primary: brand,
    onPrimary: const Color(0xFFFFFFFF),
    secondaryContainer: const Color(0xFFEDEDF0),
    onSecondaryContainer: const Color(0xFF1C1C1F),
    surface: const Color(0xFFFFFFFF),
    onSurface: const Color(0xFF1C1C1F),
    onSurfaceVariant: const Color(0xFF6B6B73),
    surfaceDim: const Color(0xFFE6E6E9),
    surfaceBright: const Color(0xFFFFFFFF),
    surfaceContainerLowest: const Color(0xFFFFFFFF),
    surfaceContainerLow: const Color(0xFFF7F7F8),
    surfaceContainer: const Color(0xFFF2F2F4),
    surfaceContainerHigh: const Color(0xFFEDEDF0),
    surfaceContainerHighest: const Color(0xFFE6E6E9),
    outline: const Color(0xFF8A8A93),
    outlineVariant: const Color(0xFFE6E6E9),
    inverseSurface: const Color(0xFF2A2A2E),
    onInverseSurface: const Color(0xFFEDEDEF),
    surfaceTint: Colors.transparent,
  );

  static final ColorScheme _darkScheme = _seeded(Brightness.dark).copyWith(
    primary: const Color(0xFF6E9BF0),
    onPrimary: const Color(0xFF111113),
    secondaryContainer: const Color(0xFF242428),
    onSecondaryContainer: const Color(0xFFEDEDEF),
    surface: const Color(0xFF111113),
    onSurface: const Color(0xFFEDEDEF),
    onSurfaceVariant: const Color(0xFF9A9AA3),
    surfaceDim: const Color(0xFF111113),
    surfaceBright: const Color(0xFF2A2A2E),
    surfaceContainerLowest: const Color(0xFF0C0C0E),
    surfaceContainerLow: const Color(0xFF19191C),
    surfaceContainer: const Color(0xFF1E1E21),
    surfaceContainerHigh: const Color(0xFF242428),
    surfaceContainerHighest: const Color(0xFF2A2A2E),
    outline: const Color(0xFF6B6B73),
    outlineVariant: const Color(0xFF2A2A2E),
    inverseSurface: const Color(0xFFEDEDEF),
    onInverseSurface: const Color(0xFF1C1C1F),
    surfaceTint: Colors.transparent,
  );

  static ColorScheme _seeded(Brightness brightness) => ColorScheme.fromSeed(
    seedColor: brand,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );

  static ThemeData _build(ColorScheme scheme, StatusColors status) => ThemeData(
    colorScheme: scheme,
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      titleSmall: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(fontSize: 15),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.medium),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      elevation: 0,
      backgroundColor: scheme.surface,
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: _navigationColor(scheme, states)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w400,
          color: _navigationColor(scheme, states),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        visualDensity: const VisualDensity(vertical: -2),
        tapTargetSize: MaterialTapTargetSize.padded,
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? scheme.onSurface : null,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.surface
              : scheme.onSurfaceVariant,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.small),
          ),
        ),
      ),
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainer),
      constraints: const BoxConstraints(minHeight: 48),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.medium),
        ),
      ),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: scheme.primary,
      textColor: scheme.onPrimary,
    ),
    listTileTheme: const ListTileThemeData(
      visualDensity: VisualDensity.compact,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: _buttonSize),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: _buttonSize,
        foregroundColor: scheme.onSurface,
      ),
    ),
    bottomAppBarTheme: BottomAppBarThemeData(
      color: scheme.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    extensions: [status],
  );

  static Color _navigationColor(ColorScheme scheme, Set<WidgetState> states) =>
      states.contains(WidgetState.selected)
      ? scheme.onSurface
      : scheme.onSurfaceVariant;
}
