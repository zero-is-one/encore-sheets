import 'package:material_ui/material_ui.dart';

/// A small dot in a category's color, marking its values and its Filters
/// section.
class ColorDot extends StatelessWidget {
  const ColorDot({required this.color, this.size = 7, super.key});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
