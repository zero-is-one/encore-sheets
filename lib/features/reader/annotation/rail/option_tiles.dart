import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// The small drawing on an [OptionTiles] tile: the mark the choice makes.
enum TileGlyph {
  roundEnds,
  flatEnds,
  freehand,
  box,
  straight,
  pressure,
  dashed,
}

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
          child: _Tile(tile: t, on: i == selected, onTap: () => onSelect(i)),
        ),
    ],
  );
}

/// One tile of an [OptionToggles] row, switched [on] or off by [onTap].
typedef OptionToggle = ({
  TileGlyph glyph,
  String label,
  bool on,
  VoidCallback onTap,
});

/// A row of equal tiles like [OptionTiles], each switched on or off on its
/// own; a check in the corner says which are on.
class OptionToggles extends StatelessWidget {
  const OptionToggles({required this.toggles, super.key});

  final List<OptionToggle> toggles;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      for (final t in toggles)
        Expanded(
          child: _Tile(
            tile: (glyph: t.glyph, label: t.label),
            on: t.on,
            onTap: t.onTap,
            toggle: true,
          ),
        ),
    ],
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.tile,
    required this.on,
    required this.onTap,
    this.toggle = false,
  });

  final OptionTile tile;
  final bool on;
  final VoidCallback onTap;

  /// Switched on and off on its own (shows a check), not picked from a row.
  final bool toggle;

  @override
  Widget build(BuildContext context) {
    final face = Padding(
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
    );
    return Semantics(
      selected: toggle ? null : on,
      toggled: toggle ? on : null,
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
        child: toggle
            ? Stack(
                children: [
                  face,
                  Positioned(top: 5, right: 5, child: _Check(on: on)),
                ],
              )
            : face,
      ),
    );
  }
}

/// The corner check of an on/off tile: an empty ring when off, a filled
/// amber dot with a tick when [on].
class _Check extends StatelessWidget {
  const _Check({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 13,
    height: 13,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? EncoreColors.amber : null,
      border: Border.all(
        color: on ? EncoreColors.amber : EncoreColors.white(0.4),
        width: 1.5,
      ),
    ),
    child: on
        ? const AppIcon(TablerIcons.check, size: 9, color: EncoreColors.ink)
        : null,
  );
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
      case TileGlyph.pressure:
        // A stroke that swells in the middle and thins to points.
        final path = Path()
          ..moveTo(4, 13)
          ..cubicTo(12, 12, 15, 5, 21, 6)
          ..cubicTo(27, 7, 30, 12, 36, 9)
          ..cubicTo(30, 14, 26, 10, 21, 9.5)
          ..cubicTo(15, 9, 12, 14.5, 4, 13)
          ..close();
        canvas.drawPath(path, Paint()..color = color);
      case TileGlyph.dashed:
        for (var x = 5.0; x < 36; x += 9) {
          canvas.drawLine(
            Offset(x, 10),
            Offset(x + 4, 10),
            stroke(3, StrokeCap.round),
          );
        }
    }
  }

  @override
  bool shouldRepaint(TileGlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
