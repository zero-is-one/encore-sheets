import 'package:material_ui/material_ui.dart';

/// Draws the keyboard focus ring around [child]: a 2 px white ring outside
/// the control, 2 px away from its edge, following its corner [radius].
///
/// Shows only while something inside [child] has focus AND the focus came
/// from the keyboard (Flutter's traditional highlight mode): a tap or a
/// click never shows it. Layout is unchanged: the ring paints outside the
/// child's box, so give it room if an ancestor clips.
///
/// `Tap`, `PressTap` and `EncoreSwitch` already wear one; wrap any other
/// focusable control the same way.
class FocusRing extends StatefulWidget {
  const FocusRing({required this.child, this.radius = 12, super.key});

  final Widget child;

  /// The control's corner radius; the ring's corners follow it.
  final double radius;

  /// Ring thickness and its gap from the control's edge.
  static const width = 2.0;
  static const gap = 2.0;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;
  bool _keyboard = _isKeyboard;

  static bool get _isKeyboard =>
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_modeChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_modeChanged);
    super.dispose();
  }

  void _modeChanged(FocusHighlightMode mode) {
    final keyboard = mode == FocusHighlightMode.traditional;
    if (keyboard != _keyboard) setState(() => _keyboard = keyboard);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (on) => setState(() => _focused = on),
      child: CustomPaint(
        foregroundPainter: _focused && _keyboard
            ? _RingPainter(widget.radius)
            : null,
        child: widget.child,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    // Ring starts [gap] out; the stroke is centered on its path.
    const out = FocusRing.gap + FocusRing.width / 2;
    final rect = (Offset.zero & size).inflate(out);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius + out)),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = FocusRing.width,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.radius != radius;
}
