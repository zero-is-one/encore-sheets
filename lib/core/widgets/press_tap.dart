import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../theme/encore_colors.dart';
import 'focus_ring.dart';
import 'hit_area.dart';

/// A tappable surface that acts the moment it is pressed, not when the
/// finger lifts, and lights within a few milliseconds instead of growing
/// a ripple: for
/// toolbar buttons that open menus, where waiting for the release feels
/// slow. Enter and Space still press it once focused, and screen readers
/// see a button. Keyboard focus shows a [FocusRing], not a wash.
class PressTap extends StatefulWidget {
  const PressTap({
    required this.onPress,
    required this.child,
    this.radius = 8,
    this.color = Colors.transparent,
    this.border,
    this.minHit = kMinHit,
    super.key,
  });

  final VoidCallback onPress;
  final Widget child;
  final double radius;
  final Color color;
  final BoxBorder? border;

  /// The smallest square it takes presses in, around its center, when
  /// it is drawn smaller (see [HitArea]). Its look and layout don't change.
  final double minHit;

  @override
  State<PressTap> createState() => _PressTapState();
}

class _PressTapState extends State<PressTap> {
  bool _pressed = false;
  bool _hovered = false;

  void _down(PointerDownEvent event) {
    // The primary button only: a right click or a pen's side button
    // isn't a press.
    if (event.buttons & kPrimaryButton == 0) return;
    setState(() => _pressed = true);
    widget.onPress();
  }

  void _up(PointerEvent _) {
    if (_pressed) setState(() => _pressed = false);
  }

  /// White over [PressTap.color]: strongest while held.
  Color get _fill {
    final glow = _pressed
        ? 0.14
        : _hovered
        ? 0.06
        : 0.0;
    if (glow == 0) return widget.color;
    return Color.alphaBlend(EncoreColors.white(glow), widget.color);
  }

  @override
  Widget build(BuildContext context) {
    return HitArea(
      minSize: widget.minHit,
      child: FocusRing(
        radius: widget.radius,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: (on) => setState(() => _hovered = on),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onPress();
                return null;
              },
            ),
          },
          child: Semantics(
            button: true,
            onTap: widget.onPress,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _down,
              onPointerUp: _up,
              onPointerCancel: _up,
              // Lights almost at once on the press, eases off a little slower.
              child: AnimatedContainer(
                duration: motion(
                  context,
                  _pressed
                      ? const Duration(milliseconds: 50)
                      : const Duration(milliseconds: 90),
                ),
                decoration: BoxDecoration(
                  color: _fill,
                  borderRadius: BorderRadius.circular(widget.radius),
                  border: widget.border,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
