import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/encore_widgets.dart';
import '../ink/ink_model.dart';
import '../ink/ink_painter.dart';
import 'stamp_draw.dart';
import 'stamps.dart';

export 'stamp_draw.dart';

/// A stamp drawn to fit a [box]-sized square, for the palette.
class StampPreview extends StatelessWidget {
  const StampPreview({
    required this.stamp,
    required this.color,
    this.box = 30,
    super.key,
  });

  final StampDef stamp;
  final Color color;
  final double box;

  @override
  Widget build(BuildContext context) {
    if (stamp is MyStamp) {
      final items = CustomStamps.shared.byId(stamp.id)?.items ?? const [];
      return SizedBox.square(
        dimension: box,
        child: CustomPaint(painter: _InkFitPainter(items, color)),
      );
    }
    if (stamp case TextStamp(:final text)) {
      return Text(text, maxLines: 1, style: textStampStyle(15, color));
    }
    // Fit the larger side in the box, but don't blow tiny marks up past
    // about real size.
    final e = stampExtent(stamp.id, 1) ?? const Size.square(1);
    final fontSize = (box / e.longestSide).clamp(8.0, box * 1.4);
    final wide = e.width / e.height > 1.6;
    return SizedBox(
      width: wide ? box * 1.6 : box,
      height: box,
      child: CustomPaint(
        painter: _StampPainter(
          stamp.id,
          wide ? fontSize * 1.4 : fontSize,
          color,
        ),
      ),
    );
  }
}

/// The stamp with [id] as an icon on the rail, all in [color]: as large as
/// fits the button, except that tiny marks stay small. A rubber stamp once
/// that stamp has been deleted.
class StampGlyph extends StatelessWidget {
  const StampGlyph({required this.id, required this.color, super.key});

  final String id;
  final Color color;

  static const _size = Size(28, 20);

  /// The largest font size, for marks such as a breath mark or a dot.
  static const _maxFont = 48.0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: CustomStamps.shared,
    builder: (context, _) => switch (stampById(id)) {
      null => AppIcon(TablerIcons.rubber_stamp, size: 16, color: color),
      MyStamp() => CustomPaint(
        size: _size,
        painter: _InkFitPainter(
          CustomStamps.shared.byId(id)?.items ?? const [],
          color,
        ),
      ),
      TextStamp(:final text) => SizedBox.fromSize(
        size: _size,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: textStampStyle(15, color)),
        ),
      ),
      _ => CustomPaint(
        size: _size,
        painter: _StampPainter(id, _fontSize, color),
      ),
    },
  );

  double get _fontSize {
    final e = stampExtent(id, 1) ?? const Size.square(1);
    return [
      _size.width / e.width,
      _size.height / e.height,
      _maxFont,
    ].reduce(math.min);
  }
}

/// A saved stamp's ink, scaled to fit and centred, all in [color].
class _InkFitPainter extends CustomPainter {
  _InkFitPainter(this.items, this.color) : super(repaint: StampImages.shared);

  final List<InkItem> items;
  final Color color;

  /// A page's height for its width: saved stamps are kept on a
  /// Letter-shaped page (800 × 1035).
  static const _aspect = 1035 / 800;

  @override
  void paint(Canvas canvas, Size size) {
    if (items.isEmpty) return;
    final b = inkBounds(items);
    // The width of a page that makes the ink fit the box.
    final w = [
      if (b.width > 0) size.width / b.width,
      if (b.height > 0) size.height / (b.height * _aspect),
    ].fold(double.infinity, (a, v) => v < a ? v : a);
    if (!w.isFinite) return;
    final page = Size(w, w * _aspect);
    canvas
      ..save()
      ..translate(
        size.width / 2 - b.center.dx * page.width,
        size.height / 2 - b.center.dy * page.height,
      );
    for (final i in items) {
      paintItem(canvas, page, i.recoloured(color), w / 800, 0);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InkFitPainter old) =>
      old.items != items || old.color != color;
}

/// A glyph, cue or framed stamp centred in the box.
class _StampPainter extends CustomPainter {
  _StampPainter(this.id, this.fontSize, this.color);

  final String id;
  final double fontSize;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintStamp(canvas, size.center(Offset.zero), id, fontSize, color);

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.id != id || old.fontSize != fontSize || old.color != color;
}
