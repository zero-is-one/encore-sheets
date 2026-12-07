import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';

/// A saved pen (Pencil's options on the annotation rail): name, color,
/// width and opacity.
class NamedPreset {
  NamedPreset(this.name, this.color, this.width, this.opacity);

  String name;
  Color color;
  double width;
  double opacity;
}

/// The starting presets: pencil-like greys, red and blue pens, thick black,
/// and yellow and green highlighters.
List<NamedPreset> startingPresets() => <NamedPreset>[
  NamedPreset('Pencil', const Color(0xFF9CA3AF), 1.5, 1),
  NamedPreset('Red pen', const Color(0xFFDC2626), 2, 1),
  NamedPreset('Violet', const Color(0xFF6D5BD0), 1.5, 1),
  NamedPreset('Light grey', const Color(0xFFE5E7EB), 1.5, 1),
  NamedPreset('Purple', const Color(0xFFA855F7), 2, 0.8),
  NamedPreset('Teal', const Color(0xFF14B8A6), 2, 0.8),
  NamedPreset('Marker', const Color(0xFF111111), 4, 1),
  NamedPreset('Highlighter', const Color(0xFFFACC15), 6, 0.45),
];

/// A preset as a swatch: a diagonal stroke in its color, width and
/// opacity, in a circle that's ringed when selected.
class PresetSwatch extends StatelessWidget {
  const PresetSwatch({
    required this.preset,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    super.key,
  });

  final NamedPreset preset;
  final bool selected;
  final VoidCallback onTap;

  /// Opens the pen editor.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? EncoreColors.white(0.85) : Colors.transparent,
          border: Border.all(
            color: selected ? Colors.white : Colors.transparent,
            width: 2,
          ),
        ),
        child: CustomPaint(painter: _StrokePainter(preset)),
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  const _StrokePainter(this.preset);

  final NamedPreset preset;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = size.width * 0.28;
    canvas.drawLine(
      Offset(inset, size.height - inset),
      Offset(size.width - inset, inset),
      Paint()
        ..color = preset.color.withValues(alpha: preset.opacity)
        ..strokeWidth = preset.width
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StrokePainter old) => true;
}

/// The pen's ready colors (Pencil's options, the pen editor and the Text
/// tool); any other comes from the color picker.
const penColors = [
  Color(0xFF111111),
  Color(0xFF9CA3AF),
  Color(0xFFDC2626),
  Color(0xFF2563EB),
  Color(0xFF6D5BD0),
  Color(0xFF14B8A6),
  Color(0xFFFACC15),
  Color(0xFFF472B6),
];
