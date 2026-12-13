import 'package:bitpocket/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

enum PixelArtwork {
  bucket([
    '....bbbbbb....',
    '..bb......bb..',
    '.b..........b.',
    'bbbbbbbbbbbbbb',
    'blwwlllllllllb',
    'blllllllwwlllb',
    'bbbbbbbbbbbbbb',
    'bbbbbbbbbbbbbb',
    '.bbbbbbbbbbbb.',
    '.bbbbbbbbbbbb.',
    '.bbbbbbbbbbbb.',
    '..bbbbbbbbbb..',
    '..bbbbbbbbbb..',
    '...bbbbbbbb...',
  ]),
  folder([
    '.bbbbb........',
    'bbbbbbb.......',
    'bbbbbbbbbbbbbb',
    'bllllllllllllb',
    'bllllllllllllb',
    'bllllllllllllb',
    'bllllllllllllb',
    'bllllllllllllb',
    'bllllllllllllb',
    'bbbbbbbbbbbbbb',
  ]),
  pin([
    '....bbbbbb....',
    '....bllllb....',
    '....bllllb....',
    '....bllllb....',
    '....bllllb....',
    '...bbllllbb...',
    '..bbbbbbbbbb..',
    '..bbbbbbbbbb..',
    '......bb......',
    '......bb......',
    '......bb......',
    '......bb......',
    '......bb......',
    '......b.......',
  ]),
  magnifier([
    '...bbbbb......',
    '..bblllbb.....',
    '.bbl...lbb....',
    '.bl.....lb....',
    '.bl.....lb....',
    '.bl.....lb....',
    '.bbl...lbb....',
    '..bblllbb.....',
    '...bbbbbbb....',
    '.........bbb..',
    '..........bbb.',
    '...........bbb',
    '............bb',
  ]),

  offline([
    '.....bbbb.......',
    '....bllllb......',
    '...blllllbbbb...',
    '..bllllllllllb..',
    '.bllllllllllllb.',
    'bllllllllllllllb',
    'bllllllllllllllb',
    '.bbbbbbbbbbbbbb.',
    '................',
    '.....#...#......',
    '......#.#.......',
    '.......#........',
    '......#.#.......',
    '.....#...#......',
  ]),
  alert([
    '.......b.......',
    '......bbb......',
    '......bbb......',
    '.....bbwbb.....',
    '.....bbwbb.....',
    '....bbbwbbb....',
    '....bbbwbbb....',
    '...bbbbwbbbb...',
    '...bbbbbbbbb...',
    '..bbbbbwbbbbb..',
    '..bbbbbbbbbbb..',
    '.bbbbbbbbbbbbb.',
  ]),
  lock([
    '...bbbbbb...',
    '..bb....bb..',
    '..b......b..',
    '..b......b..',
    '..b......b..',
    'bbbbbbbbbbbb',
    'bllllllllllb',
    'bllllbbllllb',
    'bllllbbllllb',
    'bllllllllllb',
    'bbbbbbbbbbbb',
  ]);

  new(this.rows);

  final List<String> rows;
}

class PixelArt extends StatelessWidget {
  const new(this.artwork, {this.size = 96, super.key});

  final PixelArtwork artwork;

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _PixelPainter(artwork.rows, {
          'b': colors.primary,
          'l': colors.primaryContainer,
          'w': colors.surface,
          '#': colors.onSurfaceVariant,
        }),
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const new({this.size = 96, super.key});

  static const Map<String, Color> _palette = {
    'b': Color(0xFFFFFFFF),
    'l': AppTheme.brand,
    'w': Color(0xFFFFFFFF),
  };

  static const _lightTile = [Color(0xFFC6CDDA), Color(0xFF7A869B)];

  static const _darkTile = [Color(0xFF373D49), Color(0xFF1F232A)];

  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark ? _darkTile : _lightTile,
          ),
          borderRadius: BorderRadius.circular(size * 0.22),
        ),
        child: CustomPaint(
          size: Size.square(size * 0.7),
          painter: _PixelPainter(PixelArtwork.bucket.rows, _palette),
        ),
      ),
    );
  }
}

class _PixelPainter extends CustomPainter {
  new(this.rows, this.palette);

  final List<String> rows;
  final Map<String, Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = rows.first.length;
    final cell =
        (size.shortestSide / (columns > rows.length ? columns : rows.length))
            .floorToDouble();
    final left = ((size.width - cell * columns) / 2).floorToDouble();
    final top = ((size.height - cell * rows.length) / 2).floorToDouble();
    final paint = Paint();
    for (final (y, row) in rows.indexed) {
      for (var x = 0; x < columns; x++) {
        final color = palette[row[x]];
        if (color == null) continue;
        canvas.drawRect(
          Rect.fromLTWH(left + x * cell, top + y * cell, cell, cell),
          paint..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PixelPainter old) =>
      old.rows != rows || !_samePalette(old.palette);

  bool _samePalette(Map<String, Color> other) =>
      palette.entries.every((entry) => other[entry.key] == entry.value);
}
