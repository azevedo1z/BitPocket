import 'dart:math';

import 'package:material_ui/material_ui.dart';

class Avatar extends StatelessWidget {
  const new({required this.name, this.image, this.size = 36, super.key});

  final String name;
  final Uri? image;
  final double size;

  static String initialsOf(String name) {
    final words = [
      for (final word in name.trim().split(RegExp(r'[\s/_-]+')))
        if (word.isNotEmpty) word,
    ];
    if (words.isEmpty) return '?';
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return '$first$last'.toUpperCase();
  }

  static const double _minInitialsSize = 10;

  static const _lightPalette = [
    (Color(0xFFE8EEFB), Color(0xFF2F4A80)),
    (Color(0xFFEAF4EC), Color(0xFF2D5A37)),
    (Color(0xFFF6ECF6), Color(0xFF5E3A5E)),
    (Color(0xFFFBF0E4), Color(0xFF6B4A1F)),
    (Color(0xFFECECEF), Color(0xFF3A3A40)),
  ];

  static const _darkPalette = [
    (Color(0xFF1F2A40), Color(0xFFB8CBF5)),
    (Color(0xFF1E2E22), Color(0xFFB5DCBE)),
    (Color(0xFF2E2130), Color(0xFFE2C2E2)),
    (Color(0xFF33281A), Color(0xFFF0D3A8)),
    (Color(0xFF2A2A2E), Color(0xFFD4D4D8)),
  ];

  static int paletteIndexOf(String name) =>
      name.codeUnits.fold(0, (sum, unit) => sum + unit) % _lightPalette.length;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).brightness == Brightness.dark
        ? _darkPalette
        : _lightPalette;
    final (background, foreground) = palette[paletteIndexOf(name)];
    final initials = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: background,
      child: Text(
        initialsOf(name),
        style: TextStyle(
          color: foreground,
          fontSize: max(size * 0.38, _minInitialsSize),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ExcludeSemantics(
      child: ClipOval(
        child: switch (image) {
          null => initials,
          final image => Image.network(
            image.toString(),
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: pixels,
            frameBuilder: (context, child, frame, wasSynchronous) =>
                frame == null ? initials : child,
            errorBuilder: (context, error, stackTrace) => initials,
          ),
        },
      ),
    );
  }
}
