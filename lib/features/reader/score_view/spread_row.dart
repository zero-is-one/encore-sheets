import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'score_page.dart';

/// The height pages of [aspects] (width over height) take side by side, all
/// at one height with [gap] between, as large as fits in [box].
double spreadHeight(List<double> aspects, Size box, double gap) {
  final sum = aspects.fold(0.0, (a, b) => a + b);
  if (sum <= 0 || box.isEmpty) return 0;
  final width = box.width - gap * (aspects.length - 1);
  return math.max(0, math.min(box.height, width / sum));
}

/// [pages] side by side at one height, each as wide as its own shape
/// needs, as large as fits: an A4 page beside a landscape one lines up
/// along their tops and bottoms. Placed in the box by [alignment].
///
/// With [blankAt], one page shows beside an empty slot of its own shape at
/// that index, so it keeps the size it would have beside a partner.
class SpreadRow extends StatelessWidget {
  const SpreadRow({
    required this.pages,
    required this.gap,
    required this.alignment,
    this.blankAt,
    super.key,
  });

  final List<ScorePage> pages;
  final double gap;
  final Alignment alignment;
  final int? blankAt;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final blank = pages.length == 1 ? blankAt : null;
        final aspects = [for (final p in pages) p.aspect];
        if (blank != null) aspects.insert(blank, aspects.first);
        final h = spreadHeight(aspects, box.biggest, gap);
        final shown = <Widget>[for (final p in pages) p];
        if (blank != null) shown.insert(blank, const SizedBox.shrink());
        return Align(
          alignment: alignment,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: [
              for (final (i, p) in shown.indexed)
                SizedBox(width: aspects[i] * h, height: h, child: p),
            ],
          ),
        );
      },
    );
  }
}
