import 'package:material_ui/material_ui.dart';

/// Material 3 themes (U1): the wallpaper's scheme when Android provides one,
/// otherwise a scheme generated from [fallbackSeed].
abstract final class AppTheme {
  static const fallbackSeed = Color(0xFF2F6FDE);

  static ThemeData light(ColorScheme? dynamicScheme) => ThemeData(
    colorScheme: dynamicScheme ?? ColorScheme.fromSeed(seedColor: fallbackSeed),
  );

  static ThemeData dark(ColorScheme? dynamicScheme) => ThemeData(
    colorScheme:
        dynamicScheme ??
        ColorScheme.fromSeed(
          seedColor: fallbackSeed,
          brightness: Brightness.dark,
        ),
  );
}
