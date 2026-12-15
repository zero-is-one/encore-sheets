import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../drawing_presets.dart';
import '../toolbar_parts.dart';
import 'pen_silhouette_painter.dart';
import 'rail_layout.dart';
import 'rail_prefs.dart';
import 'tool_settings.dart';

/// The rail's saved pens, each drawn side-on with its nib and band in its
/// ink: a pointed nib for round ends, a chisel for flat. The pen in hand
/// is lit and slides out toward the page; tapping it again opens its
/// options. The pen markup starts with has a small dot. The dashed pen at
/// the end adds a copy of the pen in hand.
class PenRack extends StatelessWidget {
  const PenRack({required this.session, this.anchor, super.key});

  final AnnotationSession session;

  /// Put on the pen in hand, so its strip opens level with it.
  final RailAnchorLink? anchor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final inHand = s.tool == AnnotationTool.pencil
        ? AnnotationSession.penIndex
        : null;
    // The pens point at the page. On a flat rail they stand on end.
    final to = RailPrefs.shared.toPage;
    String name(NamedPreset p) => p.starts ? l10n.penStartName(p.name) : p.name;
    Widget slot(int i, NamedPreset p) => _Slot(
      label: i == inHand ? l10n.annotationToolOptions(name(p)) : name(p),
      selected: i == inHand,
      starts: p.starts,
      onTap: () => s.tapPen(i),
      child: RotatedBox(
        quarterTurns: switch (to) {
          AxisDirection.up => 3,
          AxisDirection.down => 1,
          _ => 0,
        },
        child: PenSilhouette(
          pen: p,
          lit: i == inHand,
          pointsLeft: to == AxisDirection.left,
        ),
      ),
    );
    return Flex(
      direction: RailPrefs.shared.axis,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, p) in AnnotationSession.presets.indexed)
          if (i == inHand && anchor != null)
            RailAnchor(link: anchor!, child: slot(i, p))
          else
            slot(i, p),
        _Slot(
          label: l10n.penNew,
          onTap: s.addPen,
          child: RotatedBox(
            quarterTurns: RailPrefs.shared.axis == Axis.vertical ? 0 : 1,
            child: CustomPaint(
              size: PenSilhouette.size,
              painter: _NewPenPainter(color: EncoreColors.textTertiary),
            ),
          ),
        ),
      ],
    );
  }
}

/// One place on the rack: 40 across the rail, 32 along it.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.label,
    required this.onTap,
    required this.child,
    this.selected = false,
    this.starts = false,
  });

  final String label;
  final bool selected;

  /// Markup starts with this pen: it has a [StartingPenDot].
  final bool starts;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final flat = RailPrefs.shared.axis == Axis.horizontal;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        // Slots sit flush along the rail: the hit area spills only across
        // it (within the rack), never onto the next pen.
        child: HitArea(
          child: SizedBox(
            width: flat ? 32 : 40,
            height: flat ? 40 : 32,
            child: Tap(
              onTap: onTap,
              radius: 9,
              color: selected
                  ? EncoreColors.amber.withValues(alpha: 0.16)
                  : Colors.transparent,
              child: Stack(
                children: [
                  Center(child: child),
                  // The pen in hand opens its options when tapped again.
                  if (selected) const OptionsCue(color: EncoreColors.amber),
                  if (starts) const StartingPenDot(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small amber dot on the pen markup starts with, in the corner of its
/// place on the rack away from the [OptionsCue].
class StartingPenDot extends StatelessWidget {
  const StartingPenDot({super.key});

  @override
  Widget build(BuildContext context) {
    final up = RailPrefs.shared.toPage == AxisDirection.up;
    return Positioned(
      top: up ? null : 3,
      bottom: up ? 3 : null,
      right: 3,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          color: EncoreColors.amber,
          shape: BoxShape.circle,
        ),
        child: SizedBox.square(dimension: 5),
      ),
    );
  }
}

/// A saved pen drawn side-on, [size] big: a hex pencil for round ends, a
/// marker for flat ones, in its color, with its lead or chisel sized by
/// its stroke and see-through by its opacity. When [lit] it is brighter
/// and slid out toward the nib.
class PenSilhouette extends StatelessWidget {
  const PenSilhouette({
    required this.pen,
    this.lit = false,
    this.pointsLeft = false,
    super.key,
  });

  final NamedPreset pen;
  final bool lit;
  final bool pointsLeft;

  static const size = Size(34, 14);

  /// How broad [pen]'s nib is drawn, 0 to 1: its width placed on a log
  /// scale across its kind's size range, so the nib grows with the stroke
  /// without following it one to one.
  static double nibWeight(NamedPreset pen) {
    final r = pen.flat ? ToolSettings.markerSizes : ToolSettings.penSizes;
    final w = pen.width.clamp(r.min, r.max);
    return (math.log(w / r.min) / math.log(r.max / r.min)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final drawn = CustomPaint(
      size: size,
      painter: PenSilhouettePainter(
        ink: pen.color,
        flat: pen.flat,
        opacity: pen.opacity,
        weight: nibWeight(pen),
        lit: lit,
        pointsLeft: pointsLeft,
      ),
    );
    if (!lit) return drawn;
    return Transform.translate(
      offset: Offset(pointsLeft ? -7 : 7, 0),
      child: drawn,
    );
  }
}

/// The rack's add button: a dashed pen outline with a plus.
class _NewPenPainter extends CustomPainter {
  const _NewPenPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final box = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(box, const Radius.circular(2)));
    for (final m in outline.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 4) {
        canvas.drawPath(m.extractPath(d, d + 2), line);
      }
    }
    final c = size.center(Offset.zero);
    final plus = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(c.translate(-2.6, 0), c.translate(2.6, 0), plus)
      ..drawLine(c.translate(0, -2.6), c.translate(0, 2.6), plus);
  }

  @override
  bool shouldRepaint(_NewPenPainter old) => old.color != color;
}
