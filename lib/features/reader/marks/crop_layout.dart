import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// How the crop controls are laid out: a column beside the page, or under
/// it in one row (wide), two (medium) or stacked (narrow).
enum CropBarShape { side, row, twoRows, stacked }

/// The reader's page with the crop controls beside or under it, whichever
/// leaves the page larger. The page shrinks to what's left, so the
/// controls never cover it or a corner of the crop box.
class CropLayout extends StatelessWidget {
  const CropLayout({
    required this.aspects,
    required this.controls,
    required this.child,
    super.key,
  });

  /// The shapes (width over height) of the pages showing while cropping;
  /// null when not cropping, and [child] fills the space.
  final List<double>? aspects;
  final Widget Function(BuildContext context, CropBarShape shape) controls;
  final Widget child;

  static const sideWidth = 280.0;

  /// From this width, all the controls fit in one row.
  static const rowWidth = 1180.0;

  /// From this width, they fit in two.
  static const twoRowsWidth = 700.0;

  /// Clear space around the page, so its corners aren't at the very edge
  /// of the screen or against the controls.
  static const gap = 16.0;

  /// About how tall the controls are under the page: only to choose.
  static const _rowHeight = 68.0;
  static const _twoRowsHeight = 124.0;
  static const _stackedHeight = 172.0;
  static const _pagesHeight = 54.0;

  static CropBarShape shapeFor(Size space, List<double> aspects) {
    final across = aspects.fold(0.0, (a, b) => a + b);
    double pageHeight(double width, double height) => math.min(
      height - 2 * gap,
      (width - 2 * gap) / (across <= 0 ? 1 : across),
    );
    final (shape, height) = switch (space.width) {
      >= rowWidth => (CropBarShape.row, _rowHeight),
      >= twoRowsWidth => (CropBarShape.twoRows, _twoRowsHeight),
      _ => (
        CropBarShape.stacked,
        _stackedHeight + (aspects.length > 1 ? _pagesHeight : 0),
      ),
    };
    return pageHeight(space.width - sideWidth, space.height) >
            pageHeight(space.width, space.height - height)
        ? CropBarShape.side
        : shape;
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final shape = switch (aspects) {
          final a? => shapeFor(box.biggest, a),
          null => null,
        };
        // The same widgets whether cropping or not, so the page keeps its
        // state.
        return Flex(
          direction: shape == CropBarShape.side
              ? Axis.horizontal
              : Axis.vertical,
          // Like the music, not flipped in a right-to-left language.
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: shape == null
                    ? EdgeInsets.zero
                    : EdgeInsets.fromLTRB(
                        math.max(gap, safe.left),
                        math.max(gap, safe.top),
                        shape == CropBarShape.side
                            ? gap
                            : math.max(gap, safe.right),
                        shape == CropBarShape.side
                            ? math.max(gap, safe.bottom)
                            : gap,
                      ),
                child: child,
              ),
            ),
            if (shape != null) controls(context, shape),
          ],
        );
      },
    );
  }
}
