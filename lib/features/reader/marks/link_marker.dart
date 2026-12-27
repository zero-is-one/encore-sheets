import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_theme.dart';
import 'link_look.dart';

/// One end of a link on the page: a circle in the link's [color] with its
/// [number], [radius] across on screen. The start ([landing] false) is
/// filled more than the landing. It shows pressed while a finger is on it
/// and runs [onTap] when the finger lifts; [flash] (a count) going up
/// makes it flash solid and fade. The hit area reaches a little past the
/// circle.
class LinkMarker extends StatefulWidget {
  const LinkMarker({
    required this.color,
    required this.number,
    required this.radius,
    required this.look,
    this.landing = false,
    this.night = false,
    this.selected = false,
    this.dashed = false,
    this.flash = 0,
    this.onTap,
    this.onLongPress,
    this.onDrag,
    this.onDragEnd,
    this.onDragStart,
    super.key,
  });

  final Color color;
  final int number;
  final double radius;
  final LinkLook look;
  final bool landing;

  /// Night paper: stronger fill, white outline and number.
  final bool night;
  final bool selected;

  /// Being edited: the outline shows even when the look hides it.
  final bool dashed;
  final int flash;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Dragging it: where the finger is on screen.
  final ValueChanged<Offset>? onDragStart;
  final ValueChanged<Offset>? onDrag;
  final VoidCallback? onDragEnd;

  /// Extra reach of the hit area around the circle, on screen.
  static const reach = 10.0;

  @override
  State<LinkMarker> createState() => _LinkMarkerState();
}

class _LinkMarkerState extends State<LinkMarker>
    with SingleTickerProviderStateMixin {
  bool _down = false;
  late final _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didUpdateWidget(LinkMarker old) {
    super.didUpdateWidget(old);
    // Back to 0 when another mark's turn comes.
    if (widget.flash != old.flash && widget.flash != 0) {
      unawaited(_flash.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final r = w.radius;
    final box = (r + LinkMarker.reach) * 2;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: w.onTap == null ? null : (_) => _press(true),
      onTapUp: w.onTap == null ? null : (_) => _press(false),
      onTapCancel: () => _press(false),
      onTap: w.onTap,
      onLongPress: w.onLongPress,
      onPanStart: w.onDrag == null
          ? null
          : (d) => w.onDragStart?.call(d.globalPosition),
      onPanUpdate: w.onDrag == null ? null : (d) => w.onDrag!(d.globalPosition),
      onPanEnd: w.onDrag == null ? null : (_) => w.onDragEnd?.call(),
      child: SizedBox(
        width: box,
        height: box,
        child: Center(
          child: AnimatedBuilder(
            animation: _flash,
            builder: (context, _) => CustomPaint(
              size: Size.square(r * 2),
              painter: _CirclePainter(
                color: w.color,
                fill: _fill(),
                outline: w.look.outline || w.dashed || w.selected || w.night,
                outlineColor: w.selected
                    ? Colors.white
                    : w.night
                    ? Colors.white.withValues(alpha: 0.9)
                    : Color.lerp(w.color, Colors.black, 0.35)!,
                outlineWidth: w.selected ? 3 : 1.6,
              ),
              child: w.look.numbers
                  ? Center(
                      child: Text(
                        '${w.number}',
                        style: EncoreText.sans(
                          size: (r * 0.85).clamp(9, 30),
                          weight: FontWeight.w700,
                          color: w.night
                              ? Colors.white
                              : Color.lerp(w.color, Colors.black, 0.6),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  /// How solid the circle is now: the look's fill (fainter at the
  /// landing, stronger at night), darker while pressed, solid in a flash.
  double _fill() {
    var a = widget.look.opacity * (widget.landing ? 0.5 : 1);
    if (widget.night) a = (a * 1.6).clamp(0, 0.9);
    if (_down) a = (a + 0.35).clamp(0, 1);
    final f = _flash.isAnimating
        ? 1 - Curves.easeIn.transform(_flash.value)
        : 0.0;
    return a + (1 - a) * f;
  }
}

class _CirclePainter extends CustomPainter {
  _CirclePainter({
    required this.color,
    required this.fill,
    required this.outline,
    required this.outlineColor,
    required this.outlineWidth,
  });

  final Color color;
  final double fill;
  final bool outline;
  final Color outlineColor;
  final double outlineWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = color.withValues(alpha: fill));
    if (outline) {
      canvas.drawCircle(
        c,
        r - outlineWidth / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = outlineWidth
          ..color = outlineColor,
      );
    }
  }

  @override
  bool shouldRepaint(_CirclePainter old) =>
      old.color != color ||
      old.fill != fill ||
      old.outline != outline ||
      old.outlineColor != outlineColor ||
      old.outlineWidth != outlineWidth;
}
