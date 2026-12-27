import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_theme.dart';
import 'beat_unit.dart';

/// One beat split into [count] notes under their beams: a quarter, two
/// eighths, a triplet or four sixteenths. Where the beat ([unit]) is an
/// eighth, each has one beam more; a dotted quarter splits into three
/// eighths or six sixteenths.
class BeatNotes extends StatelessWidget {
  const BeatNotes({
    required this.count,
    required this.unit,
    required this.color,
    this.height = 20,
    super.key,
  });

  final int count;
  final BeatUnit unit;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final painter = _NotesPainter(count, color, unit);
    return CustomPaint(
      size: Size(painter.width * height / _NotesPainter.height, height),
      painter: painter,
    );
  }
}

/// Draws in units of its own, [height] of them from the triplet's 3 to the
/// noteheads.
class _NotesPainter extends CustomPainter {
  _NotesPainter(this.count, this.color, this.unit);

  final int count;
  final Color color;
  final BeatUnit unit;

  static const height = 26.0;

  /// Room above the stems, for the 3.
  static const _stemTop = 8.0;
  static const _headY = 23.0;
  static const _firstX = 4.0;

  double get _gap => switch (count) {
    6 => 7.4,
    4 => 8.5,
    _ => 10,
  };
  bool get _flag => count == 1 && unit == BeatUnit.eighth;
  bool get _dot => count == 1 && unit == BeatUnit.dottedQuarter;

  int get _beams =>
      count == 1 ? 0 : (count >= 4 ? 2 : 1) + (unit == BeatUnit.eighth ? 1 : 0);

  double get width =>
      9 +
      _gap * (count - 1) +
      (_flag
          ? 4
          : _dot
          ? 6
          : 0);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / height);
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    double stem(int i) => _firstX + _gap * i + 2.9;
    for (var i = 0; i < count; i++) {
      canvas
        ..save()
        ..translate(_firstX + _gap * i, _headY)
        ..rotate(-20 * math.pi / 180)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 7, height: 5.2),
          fill,
        )
        ..restore()
        ..drawLine(
          Offset(stem(i), _headY - 1),
          Offset(stem(i), _stemTop),
          line,
        );
    }
    final left = stem(0) - 0.65;
    final right = stem(count - 1) + 0.65;
    for (var b = 0; b < _beams; b++) {
      canvas.drawRect(
        Rect.fromLTRB(left, 7.4 + b * 3.6, right, 9.6 + b * 3.6),
        fill,
      );
    }
    if (_flag) {
      canvas.drawPath(
        Path()
          ..moveTo(stem(0), _stemTop)
          ..relativeCubicTo(0.4, 3.4, 5, 4, 3.6, 8.6),
        line..strokeWidth = 1.6,
      );
    }
    if (_dot) canvas.drawCircle(const Offset(12.4, _headY - 1), 1.7, fill);
    if (count == 3 && unit != BeatUnit.dottedQuarter) {
      final three = TextPainter(
        text: TextSpan(
          text: '3',
          style: EncoreText.sans(
            size: _stemTop * 0.875,
            weight: FontWeight.w600,
            color: color,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      three.paint(canvas, Offset((left + right - three.width) / 2, -0.5));
      three.dispose();
    }
  }

  @override
  bool shouldRepaint(_NotesPainter old) =>
      old.count != count || old.color != color || old.unit != unit;
}
