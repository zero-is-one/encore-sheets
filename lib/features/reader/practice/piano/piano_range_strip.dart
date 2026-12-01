import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import 'piano_controller.dart';
import 'piano_keys.dart';

/// The whole keyboard in miniature, with a highlighted thumb over the part
/// that's showing. Drag the thumb (or tap the strip) to move up or down;
/// let go and the keyboard settles on a whole key.
class PianoRangeStrip extends StatefulWidget {
  const PianoRangeStrip({
    required this.piano,
    required this.visible,
    super.key,
  });

  final PianoController piano;

  /// White keys that fit on the keyboard.
  final double visible;

  @override
  State<PianoRangeStrip> createState() => _PianoRangeStripState();
}

class _PianoRangeStripState extends State<PianoRangeStrip> {
  double _width = 1;

  double get _first =>
      PianoLayout.clampFirst(widget.piano.first, widget.visible);

  /// White keys per pixel of strip.
  double get _scale => PianoKeys.whiteCount / _width;

  void _centreOn(double dx) => widget.piano.setFirst(
    PianoLayout.clampFirst(dx * _scale - widget.visible / 2, widget.visible),
  );

  void _settle() => widget.piano.setFirst(_first.roundToDouble());

  /// Moves a whole octave up or down (for screen readers).
  void _octave(int dir) => widget.piano.setFirst(
    PianoLayout.clampFirst(_first + 7 * dir, widget.visible),
  );

  @override
  Widget build(BuildContext context) {
    // "C3–B5": the lowest and highest whole keys showing from [first].
    String range(double first) {
      final low = PianoKeys.whiteMidi(first.round());
      final high = PianoKeys.whiteMidi(
        (first + widget.visible).floor().clamp(1, PianoKeys.whiteCount) - 1,
      );
      return '${PianoKeys.name(low)}–${PianoKeys.name(high)}';
    }

    double moved(int dir) =>
        PianoLayout.clampFirst(_first + 7 * dir, widget.visible);
    return Semantics(
      slider: true,
      label: context.l10n.pianoRange,
      value: range(_first),
      increasedValue: range(moved(1)),
      decreasedValue: range(moved(-1)),
      onIncrease: () => _octave(1),
      onDecrease: () => _octave(-1),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: LayoutBuilder(
          builder: (context, box) {
            _width = box.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                _centreOn(d.localPosition.dx);
                _settle();
              },
              onHorizontalDragStart: (d) {
                final left = _first / _scale;
                final right = (_first + widget.visible) / _scale;
                final x = d.localPosition.dx;
                if (x < left || x > right) _centreOn(x);
              },
              onHorizontalDragUpdate: (d) => widget.piano.setFirst(
                PianoLayout.clampFirst(
                  _first + d.delta.dx * _scale,
                  widget.visible,
                ),
              ),
              onHorizontalDragEnd: (_) => _settle(),
              child: CustomPaint(
                size: Size(box.maxWidth, 30),
                painter: _StripPainter(first: _first, visible: widget.visible),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  _StripPainter({required this.first, required this.visible});

  final double first;
  final double visible;

  @override
  void paint(Canvas canvas, Size size) {
    final key = size.width / PianoKeys.whiteCount;
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    canvas.drawRRect(track, Paint()..color = EncoreColors.white(0.08));
    // The black keys in miniature, and a taller tick at every C.
    final mark = Paint()..color = EncoreColors.white(0.28);
    for (var i = 1; i < PianoKeys.whiteCount; i++) {
      final midi = PianoKeys.whiteMidi(i);
      final x = i * key;
      if (midi % 12 == 0) {
        canvas.drawRect(
          Rect.fromLTWH(x - 0.5, 4, 1, size.height - 8),
          Paint()..color = EncoreColors.white(0.18),
        );
      }
      if (PianoKeys.isBlack(midi - 1)) {
        canvas.drawRect(
          Rect.fromLTWH(x - key * 0.3, 6, key * 0.6, size.height * 0.45),
          mark,
        );
      }
    }
    final thumb = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        first * key,
        1,
        (visible * key).clamp(16, size.width),
        size.height - 2,
      ),
      const Radius.circular(7),
    );
    canvas
      ..drawRRect(
        thumb,
        Paint()..color = EncoreColors.amber.withValues(alpha: 0.22),
      )
      ..drawRRect(
        thumb,
        Paint()
          ..color = EncoreColors.amber
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.first != first || old.visible != visible;
}
