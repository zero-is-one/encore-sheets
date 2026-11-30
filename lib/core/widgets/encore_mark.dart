import 'package:material_ui/material_ui.dart';
import 'package:path_drawing/path_drawing.dart';

/// The Encore Sheets logo mark (assets/brand/logo.svg), drawn in one
/// colour. [size] is its width; the height follows the logo's proportions.
class EncoreMark extends StatelessWidget {
  const EncoreMark({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  /// The logo's width / height.
  static const aspect = 146.12 / 135.43;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size / aspect,
    child: CustomPaint(painter: _MarkPainter(color)),
  );
}

/// The logo's path data, as in assets/brand/logo.svg.
const encoreMarkPathData =
    'M168.42 25.36c-.16 0-.3.3-.75 1.13-1.78 3.29-3.58 4.89-7.94 7.04-16.83 '
    '8.3-43.32 8.8-55.65 9.57-9.12.57-17.4 6.6-19.27 15.48l-7.68 36.69C85.88 '
    '81.6 92.14 79.23 110.8 78.7l50.98-1.43c10.98-.5 15.48-23.02 13.46-35.7-.93'
    '-5.84-4.06-13.54-6.49-15.96q-.21-.25-.33-.26m-92 39.31c-2.77 0-10.44 1.3'
    '-12.26 10L46.14 160.8l54.63-.04 49.45-.03c4.65 0 7.08-3.03 8.27-6.63l7.43'
    '-22.36c.34-1.3.43-2.18-1.77-2.18H85.76c-16.07 0-24.56 14.16-24.21 12.47L'
    '77.43 64.8c.02-.06-.36-.14-1-.14M56.9 82.91c-4.94-.3-11.74 1.8-13.25 9.26L'
    '29.6 160.71h11.38zm33.45 8.54c-10.11 0-13.9 7.36-16.24 18.53-.35 1.29-3.87'
    ' 17.56-4.17 20.02 7.64-8.45 12.7-11.62 25.27-11.62h52.96c4.16 0 6.15-4.24 '
    '6.8-6.22l6.3-19.36c.32-.95-.37-1.35-1.8-1.35z';

/// The logo path, moved to the origin (the SVG's translate(-29.59 -25.36)).
final Path _mark = parseSvgPathData(encoreMarkPathData)
    .shift(const Offset(-29.59, -25.36));

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 146.12;
    canvas
      ..save()
      ..scale(scale)
      ..drawPath(_mark, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}
