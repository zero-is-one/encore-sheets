import 'package:material_ui/material_ui.dart';

/// A QR-like square (not a real code): three corner finders and a fixed
/// pseudo-random grid from [seed], dark on white.
class QrPattern extends StatelessWidget {
  const QrPattern({this.seed = 7, this.size = 148, super.key});

  final int seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: CustomPaint(painter: QrPainter(seed: seed)),
    );
  }
}

/// Paints the [QrPattern] grid.
class QrPainter extends CustomPainter {
  QrPainter({required this.seed}) : cells = _grid(seed);

  final int seed;
  final List<List<bool>> cells;

  static const count = 21;

  static List<List<bool>> _grid(int seed) {
    var state = seed * 2654435761 % 4294967296;
    bool next() {
      state = (state * 1103515245 + 12345) % 2147483648;
      return (state >> 16) % 100 < 46;
    }

    return [
      for (var y = 0; y < count; y++) [for (var x = 0; x < count; x++) next()],
    ];
  }

  /// Whether (x, y) falls in a corner finder's 8×8 zone (finder plus gap).
  static bool _inFinder(int x, int y) =>
      (x < 8 && y < 8) ||
      (x >= count - 8 && y < 8) ||
      (x < 8 && y >= count - 8);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / count;
    final dark = Paint()..color = const Color(0xFF15161B);
    for (var y = 0; y < count; y++) {
      for (var x = 0; x < count; x++) {
        if (_inFinder(x, y) || !cells[y][x]) continue;
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), dark);
      }
    }
    for (final (fx, fy) in [(0, 0), (count - 7, 0), (0, count - 7)]) {
      final o = Offset(fx * cell, fy * cell);
      canvas
        ..drawRect(o & Size.square(cell * 7), dark)
        ..drawRect(
          (o + Offset(cell, cell)) & Size.square(cell * 5),
          Paint()..color = Colors.white,
        )
        ..drawRect(
          (o + Offset(cell * 2, cell * 2)) & Size.square(cell * 3),
          dark,
        );
    }
  }

  @override
  bool shouldRepaint(QrPainter oldDelegate) => oldDelegate.seed != seed;
}
