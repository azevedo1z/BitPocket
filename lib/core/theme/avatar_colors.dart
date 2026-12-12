import 'package:material_ui/material_ui.dart';

@immutable
class AvatarColors extends ThemeExtension<AvatarColors> {
  const new(this.pairs);

  static const light = AvatarColors([
    (Color(0xFFE8EEFB), Color(0xFF2F4A80)),
    (Color(0xFFEAF4EC), Color(0xFF2D5A37)),
    (Color(0xFFF6ECF6), Color(0xFF5E3A5E)),
    (Color(0xFFFBF0E4), Color(0xFF6B4A1F)),
    (Color(0xFFECECEF), Color(0xFF3A3A40)),
  ]);

  static const dark = AvatarColors([
    (Color(0xFF1F2A40), Color(0xFFB8CBF5)),
    (Color(0xFF1E2E22), Color(0xFFB5DCBE)),
    (Color(0xFF2E2130), Color(0xFFE2C2E2)),
    (Color(0xFF33281A), Color(0xFFF0D3A8)),
    (Color(0xFF2A2A2E), Color(0xFFD4D4D8)),
  ]);

  static AvatarColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AvatarColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  final List<(Color background, Color foreground)> pairs;

  (Color background, Color foreground) forName(String name) =>
      pairs[name.codeUnits.fold(0, (sum, unit) => sum + unit) % pairs.length];

  @override
  AvatarColors copyWith({List<(Color, Color)>? pairs}) =>
      AvatarColors(pairs ?? this.pairs);

  @override
  AvatarColors lerp(AvatarColors? other, double t) {
    if (other == null) return this;
    return AvatarColors([
      for (var index = 0; index < pairs.length; index++)
        (
          Color.lerp(pairs[index].$1, other.pairs[index].$1, t)!,
          Color.lerp(pairs[index].$2, other.pairs[index].$2, t)!,
        ),
    ]);
  }
}
