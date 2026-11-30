import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';

/// A saved pen style in the annotation toolbar.
typedef DrawingPreset = ({Color color, double width, double opacity});

/// The starting presets: pencil-like greys, red and blue pens, thick black,
/// and yellow and green highlighters.
const samplePresets = <DrawingPreset>[
  (color: Color(0xFF9CA3AF), width: 1.5, opacity: 1),
  (color: Color(0xFFDC2626), width: 2, opacity: 1),
  (color: Color(0xFF6D5BD0), width: 1.5, opacity: 1),
  (color: Color(0xFFE5E7EB), width: 1.5, opacity: 1),
  (color: Color(0xFFA855F7), width: 2, opacity: 0.8),
  (color: Color(0xFF14B8A6), width: 2, opacity: 0.8),
  (color: Color(0xFF111111), width: 4, opacity: 1),
  (color: Color(0xFFFACC15), width: 6, opacity: 0.45),
];

/// A preset as a swatch: a diagonal stroke in its color, width and
/// opacity, in a circle that's ringed when selected.
class PresetSwatch extends StatelessWidget {
  const PresetSwatch({
    required this.preset,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final DrawingPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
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

  final DrawingPreset preset;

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
  bool shouldRepaint(_StrokePainter old) => old.preset != preset;
}
