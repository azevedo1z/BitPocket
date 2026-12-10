import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const brand = Color(0xFF2F6FDE);

  static const _buttonSize = Size(64, 48);

  static ThemeData light({ColorScheme? wallpaper}) =>
      _build(Brightness.light, StatusColors.light, wallpaper);

  static ThemeData dark({ColorScheme? wallpaper}) =>
      _build(Brightness.dark, StatusColors.dark, wallpaper);

  static ThemeData _build(
    Brightness brightness,
    StatusColors status,
    ColorScheme? wallpaper,
  ) {
    final scheme =
        wallpaper ??
        ColorScheme.fromSeed(
          seedColor: brand,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        );
    return ThemeData(
      colorScheme: scheme,
      listTileTheme: const ListTileThemeData(
        visualDensity: VisualDensity.compact,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: _buttonSize),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: _buttonSize),
      ),
      extensions: [
        if (wallpaper == null)
          status
        else
          status.harmonizedWith(scheme.primary),
      ],
    );
  }
}
