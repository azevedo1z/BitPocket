import 'dart:math';

import 'package:bitpocket/core/theme/avatar_colors.dart';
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

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = AvatarColors.of(context).forName(name);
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
