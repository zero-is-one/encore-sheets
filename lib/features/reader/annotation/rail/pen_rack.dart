import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../drawing_presets.dart';
import 'rail_prefs.dart';
import 'tool_settings.dart';

/// The rail's saved pens, each drawn side-on with its nib and band in its
/// ink: a pointed nib for round ends, a chisel for flat. The pen in hand
/// is lit and slides out toward the page; tapping it again opens its
/// options. The dashed pen at the end adds a copy of the pen in hand.
class PenRack extends StatelessWidget {
  const PenRack({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final inHand = s.tool == AnnotationTool.pencil
        ? AnnotationSession.penIndex
        : null;
    // The pens point at the page: left while the rail is on the right.
    final left = RailPrefs.shared.right;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, p) in AnnotationSession.presets.indexed)
          _Slot(
            label: i == inHand ? l10n.annotationToolOptions(p.name) : p.name,
            selected: i == inHand,
            onTap: () => s.tapPen(i),
            child: PenSilhouette(
              pen: p,
              lit: i == inHand,
              pointsLeft: left,
            ),
          ),
        _Slot(
          label: l10n.penNew,
          onTap: s.addPen,
          child: CustomPaint(
            size: PenSilhouette.size,
            painter: _NewPenPainter(color: EncoreColors.white(0.55)),
          ),
        ),
      ],
    );
  }
}

/// One 40 × 32 place on the rack.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.label,
    required this.onTap,
    required this.child,
    this.selected = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: SizedBox(
          width: 40,
          height: 32,
          child: Tap(
            onTap: onTap,
            radius: 9,
            color: selected
                ? EncoreColors.amber.withValues(alpha: 0.16)
                : Colors.transparent,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

/// A saved pen drawn side-on, [size] big: its barrel pale (brighter when
/// [lit], and slid out toward the nib), its band and nib in its color.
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

  static const size = Size(34, 10);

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
        weight: nibWeight(pen),
        body: lit ? const Color(0xFFE4E1D9) : const Color(0xFFB8B5AE),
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

/// Paints the pen on a 36 × 10 grid scaled to the box, pointing right
/// (mirrored when [pointsLeft]). The nib is broader as [weight] goes from
/// 0 to 1. The ink parts get a pale edge so dark ink shows on the dark
/// rail.
class PenSilhouettePainter extends CustomPainter {
  const PenSilhouettePainter({
    required this.ink,
    required this.flat,
    required this.body,
    this.weight = 0.3,
    this.pointsLeft = false,
  });

  final Color ink;
  final bool flat;
  final Color body;
  final double weight;
  final bool pointsLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 36;
    canvas
      ..save()
      ..translate(pointsLeft ? size.width : 0, (size.height - 10 * k) / 2)
      ..scale(pointsLeft ? -k : k, k);
    final fill = Paint()..color = body;
    final inkFill = Paint()..color = ink.withValues(alpha: 1);
    final edge = Paint()
      ..color = EncoreColors.paperWhite.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.45;
    void inked(Path p) => canvas
      ..drawPath(p, inkFill)
      ..drawPath(p, edge);
    if (flat) {
      // Square barrel and collar, a chisel cut flat across.
      canvas
        ..drawRect(const Rect.fromLTWH(0, 0.5, 18, 9), fill)
        ..drawRect(const Rect.fromLTWH(18.5, 1.5, 4, 7), fill);
      // The chisel's cut face, from a narrow edge to nearly the collar.
      final face = 1.8 + 5.2 * weight;
      inked(
        Path()
          ..moveTo(23, 1.5)
          ..lineTo(30, 1.5)
          ..lineTo(34, 8.5 - face)
          ..lineTo(34, 8.5)
          ..lineTo(23, 8.5)
          ..close(),
      );
      inked(Path()..addRect(const Rect.fromLTWH(3, 0.5, 2.6, 9)));
    } else {
      // Rounded barrel, grip and cone, a pointed nib: half as tall at its
      // root as [h], and [tip] at its point.
      final h = 0.75 + 1.05 * weight;
      final tip = 0.25 + 0.65 * weight;
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 1.5, 19, 7),
            const Radius.circular(1.5),
          ),
          fill,
        )
        ..drawRect(const Rect.fromLTWH(19.5, 2.5, 5, 5), fill)
        ..drawPath(
          Path()
            ..moveTo(25, 2.5)
            ..lineTo(31, 5 - h)
            ..lineTo(31, 5 + h)
            ..lineTo(25, 7.5)
            ..close(),
          fill,
        );
      inked(
        Path()
          ..moveTo(31, 5 - h)
          ..lineTo(35.5, 5 - tip)
          ..lineTo(35.5, 5 + tip)
          ..lineTo(31, 5 + h)
          ..close(),
      );
      inked(Path()..addRect(const Rect.fromLTWH(3, 1.5, 2.6, 7)));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PenSilhouettePainter old) =>
      old.ink != ink ||
      old.flat != flat ||
      old.body != body ||
      old.weight != weight ||
      old.pointsLeft != pointsLeft;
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
