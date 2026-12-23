import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import 'score_page.dart';

/// Half page view, half-way through a turn: the top of the next page
/// ([top]) above [split], over the rest of this page ([bottom]) below it,
/// with a faint seam between. Only the half already played changes, so a
/// turn can come early without moving the music being read. The box is
/// [bottom]'s shape; [top] shows at the same width from its own top, so a
/// next page of another shape keeps its own.
class HalfSpread extends StatelessWidget {
  const HalfSpread({
    required this.top,
    required this.bottom,
    required this.split,
    super.key,
  });

  final ScorePage top;
  final ScorePage bottom;

  /// Where the halves meet, as a fraction of [bottom]'s height.
  final double split;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: bottom.aspect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            clipper: _Band(0, split),
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: double.infinity,
              child: top,
            ),
          ),
          ClipRect(clipper: _Band(split, 1), child: bottom),
          IgnorePointer(
            child: Align(
              alignment: Alignment(0, split * 2 - 1),
              child: Container(
                height: 1.5,
                color: EncoreColors.ink.withValues(alpha: 0.18),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The band of the page from [from] to [to] (fractions of its height).
class _Band extends CustomClipper<Rect> {
  const _Band(this.from, this.to);

  final double from;
  final double to;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, from * size.height, size.width, to * size.height);

  @override
  Rect getApproximateClipRect(Size size) => getClip(size);

  @override
  bool shouldReclip(_Band old) => old.from != from || old.to != to;
}
