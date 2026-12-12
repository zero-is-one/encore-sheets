import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import 'ruler_guide.dart';

/// The ruler over the page while marking up: a semi-transparent straight
/// band with tick marks. Drag it to move it; turn two fingers to rotate
/// it (it settles on level, 45° and upright). Only the band itself takes
/// touches, so drawing beside it goes to the page.
class RulerLayer extends StatefulWidget {
  const RulerLayer({required this.ruler, super.key});

  final RulerGuide ruler;

  @override
  State<RulerLayer> createState() => _RulerLayerState();
}

class _RulerLayerState extends State<RulerLayer> {
  double _startAngle = 0;
  final _drag = RulerDrag();

  /// Two fingers are turning it: the angle shows.
  bool _turning = false;

  RulerGuide get _r => widget.ruler;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // First shown: across the middle of the screen. The layer fills the
        // screen, so its local coordinates are the global ones.
        if (_r.centre == null) {
          final origin =
              (context.findRenderObject() as RenderBox?)?.localToGlobal(
                Offset.zero,
              ) ??
              Offset.zero;
          _r.centre = origin + box.biggest.center(Offset.zero);
        }
        return ListenableBuilder(
          listenable: _r,
          builder: (context, _) => _band(context),
        );
      },
    );
  }

  Widget _band(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero)
        : Offset.zero;
    final c = _r.centre! - origin;
    const l = RulerGuide.length;
    const t = RulerGuide.thickness;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: c.dx - l / 2,
          top: c.dy - t / 2,
          width: l,
          height: t,
          child: Transform.rotate(
            angle: _r.angle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (d) {
                _startAngle = _r.angle;
                _drag.start(d.focalPoint, d.pointerCount);
                setState(() => _turning = d.pointerCount > 1);
              },
              onScaleUpdate: (d) {
                // Screen coordinates: focalPointDelta is in the band's
                // turned frame, so it ran against the finger once turned.
                _r.moveBy(_drag.step(d.focalPoint, d.pointerCount));
                if (d.pointerCount > 1) {
                  if (!_turning) setState(() => _turning = true);
                  _r.turnTo(_startAngle + d.rotation);
                }
              },
              onScaleEnd: (_) => setState(() => _turning = false),
              child: CustomPaint(
                painter: _RulerPainter(),
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _turning ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Transform.rotate(
                      angle: RulerGuide.labelTurn(_r.angle),
                      child: Text(
                        '${_r.degrees}°',
                        style: EncoreText.sans(
                          size: TextSize.subhead,
                          weight: FontWeight.w700,
                          color: EncoreColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The band: frosted white with darker edges, and ticks every 10 px
/// (longer every 50) along both edges.
class _RulerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final band = Offset.zero & size;
    canvas.drawRect(band, Paint()..color = const Color(0x8CE8E8E8));
    final edge = Paint()
      ..color = const Color(0x99777777)
      ..strokeWidth = 1.5;
    canvas
      ..drawLine(Offset.zero, Offset(size.width, 0), edge)
      ..drawLine(Offset(0, size.height), Offset(size.width, size.height), edge);
    final tick = Paint()
      ..color = const Color(0x80555555)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 10) {
      final long = (x / 10).round() % 5 == 0;
      final h = long ? 14.0 : 7.0;
      canvas
        ..drawLine(Offset(x, 0), Offset(x, h), tick)
        ..drawLine(
          Offset(x, size.height),
          Offset(x, size.height - math.min(h, size.height / 2)),
          tick,
        );
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) => false;
}
