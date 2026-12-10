import 'package:bitpocket/core/theme/status_colors.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const brand = Color(0xFF2F6FDE);

  static const _buttonSize = Size(64, 48);

  static final ThemeData light = _build(Brightness.light, StatusColors.light);

  static final ThemeData dark = _build(Brightness.dark, StatusColors.dark);

  static ThemeData _build(Brightness brightness, StatusColors status) =>
      ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: brand,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ),
        listTileTheme: const ListTileThemeData(
          visualDensity: VisualDensity.compact,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: _buttonSize),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(minimumSize: _buttonSize),
        ),
        extensions: [status],
      );
}
