import 'package:material_ui/material_ui.dart';

import '../settings/general_settings.dart';

/// A spread turning in as [animation] runs 0 to 1 (Settings › Page
/// transitions): fading in, swinging in from its spine ([PageTransition.curl])
/// or, for any other, sliding a little way in [direction] as it fades.
///
/// The fade isn't an opacity over the spread, which would draw the whole
/// spread again off screen every frame: the spread is on the [stage], so
/// covering it with the stage's color, less and less of it, looks just the
/// same. Every spread is wrapped alike, the turning one and those beside
/// it (with [kAlwaysCompleteAnimation]), so a spread keeps its pages
/// (drawings, ink, links) as it becomes the one turned to.
class TurnMotion extends StatelessWidget {
  const TurnMotion({
    required this.animation,
    required this.kind,
    required this.direction,
    required this.stage,
    required this.child,
    super.key,
  });

  final Animation<double> animation;
  final PageTransition kind;
  final int direction;
  final Color stage;
  final Widget child;

  Matrix4 _transform(double t) => switch (kind) {
    PageTransition.fade || PageTransition.off => Matrix4.identity(),
    // A page swinging in from its spine, like turning a leaf.
    PageTransition.curl =>
      Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY((direction >= 0 ? -1 : 1) * (1 - t) * 1.2),
    _ => Matrix4.translationValues(direction * 28 * (1 - t), 0, 0),
  };

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _Veil(animation, kind, stage),
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) => Transform(
          alignment: direction >= 0
              ? Alignment.centerLeft
              : Alignment.centerRight,
          transform: _transform(animation.value),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

/// The stage's color over the turning spread: as much as the spread is
/// still faded out.
class _Veil extends CustomPainter {
  _Veil(this.animation, this.kind, this.stage) : super(repaint: animation);

  final Animation<double> animation;
  final PageTransition kind;
  final Color stage;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final hidden = switch (kind) {
      PageTransition.off => 0.0,
      PageTransition.fade => 1 - t,
      PageTransition.curl => 0.6 * (1 - t),
      _ => 0.65 * (1 - t),
    };
    if (hidden <= 0.001) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = stage.withValues(alpha: hidden.clamp(0.0, 1.0)),
    );
  }

  @override
  bool shouldRepaint(_Veil old) =>
      !identical(old.animation, animation) ||
      old.kind != kind ||
      old.stage != stage;
}
