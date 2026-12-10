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
  const new({this.size = 96, super.key}) : _boxed = true;

  const new plain({this.size = 96, super.key}) : _boxed = false;

  static const _palette = {
    'b': Color(0xFFFFFFFF),
    'l': Color(0xFFA9C6FF),
    'w': Color(0xFFDCE8FF),
  };

  final double size;
  final bool _boxed;

  @override
  Widget build(BuildContext context) {
    final bucket = CustomPaint(
      size: Size.square(_boxed ? size * 0.7 : size),
      painter: _PixelPainter(PixelArtwork.bucket.rows, _palette),
    );
    return ExcludeSemantics(
      child: _boxed
          ? Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.brand,
                borderRadius: BorderRadius.circular(size * 0.22),
              ),
              child: bucket,
            )
          : bucket,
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
