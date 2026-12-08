import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// The small drawing on an [OptionTiles] tile: the mark the choice makes.
enum TileGlyph { roundEnds, flatEnds, freehand, box, straight }

/// One tile of an [OptionTiles] row.
typedef OptionTile = ({TileGlyph glyph, String label});

/// A row of equal tiles, each a drawing of what it does over a short
/// word; [selected] is lit amber with the rail's ring.
class OptionTiles extends StatelessWidget {
  const OptionTiles({
    required this.tiles,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<OptionTile> tiles;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      for (final (i, t) in tiles.indexed)
        Expanded(
          child: _Tile(
            tile: t,
            on: i == selected,
            onTap: () => onSelect(i),
          ),
        ),
    ],
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.tile, required this.on, required this.onTap});

  final OptionTile tile;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: on,
      button: true,
      label: tile.label,
      excludeSemantics: true,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.14)
            : EncoreColors.white(0.07),
        border: on
            ? Border.all(
                color: EncoreColors.amber.withValues(alpha: 0.65),
                width: 1.5,
              )
            : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              CustomPaint(
                size: const Size(36, 18),
                painter: TileGlyphPainter(
                  tile.glyph,
                  on ? EncoreColors.amber : EncoreColors.white(0.55),
                ),
              ),
              Text(
                tile.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 11.5,
                  color: EncoreColors.white(on ? 0.95 : 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws a [TileGlyph] in [color] on a 36 × 18 tile.
class TileGlyphPainter extends CustomPainter {
  const TileGlyphPainter(this.glyph, this.color);

  final TileGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 20);
    Paint stroke(double w, StrokeCap cap) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = cap;
    switch (glyph) {
      case TileGlyph.roundEnds:
        canvas.drawLine(
          const Offset(8, 10),
          const Offset(32, 10),
          stroke(12, StrokeCap.round),
        );
      case TileGlyph.flatEnds:
        canvas.drawLine(
          const Offset(4, 10),
          const Offset(36, 10),
          stroke(12, StrokeCap.butt),
        );
      case TileGlyph.freehand:
        final path = Path()
          ..moveTo(4, 13)
          ..cubicTo(10, 5, 16, 5, 20, 10)
          ..cubicTo(24, 15, 30, 15, 36, 7);
        canvas.drawPath(path, stroke(5, StrokeCap.butt));
      case TileGlyph.box:
        canvas.drawRect(
          const Rect.fromLTWH(5, 4, 30, 12),
          Paint()..color = color,
        );
      case TileGlyph.straight:
        canvas.drawLine(
          const Offset(4, 10),
          const Offset(36, 10),
          stroke(5, StrokeCap.butt),
        );
    }
  }

  @override
  bool shouldRepaint(TileGlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
