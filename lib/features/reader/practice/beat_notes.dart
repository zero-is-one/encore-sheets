import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_theme.dart';

/// One beat split into [count] notes under their beams: a quarter, two
/// eighths, a triplet or four sixteenths. Where the beat is an eighth
/// ([eighths]), each has one beam more.
class BeatNotes extends StatelessWidget {
  const BeatNotes({
    required this.count,
    required this.eighths,
    required this.color,
    this.height = 20,
    super.key,
  });

  final int count;
  final bool eighths;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final painter = _NotesPainter(count, color, eighths: eighths);
    return CustomPaint(
      size: Size(painter.width * height / _NotesPainter.height, height),
      painter: painter,
    );
  }
}

/// Draws in units of its own, [height] of them from the triplet's 3 to the
/// noteheads.
class _NotesPainter extends CustomPainter {
  _NotesPainter(this.count, this.color, {required this.eighths});

  final int count;
  final Color color;
  final bool eighths;

  static const height = 26.0;

  /// Room above the stems, for the 3.
  static const _stemTop = 8.0;
  static const _headY = 23.0;
  static const _firstX = 4.0;

  double get _gap => count == 4 ? 8.5 : 10;
  bool get _flag => count == 1 && eighths;

  int get _beams => count == 1 ? 0 : (count == 4 ? 2 : 1) + (eighths ? 1 : 0);

  double get width => 9 + _gap * (count - 1) + (_flag ? 4 : 0);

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
    if (count == 3) {
      final three = TextPainter(
        text: TextSpan(
          text: '3',
          style: EncoreText.sans(
            size: 7,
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
      old.count != count || old.color != color || old.eighths != eighths;
}
