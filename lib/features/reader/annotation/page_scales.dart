import 'package:material_ui/material_ui.dart';

import '../pages_shown.dart';

/// The pages laid out for marking up, and how large ink shows on them:
/// the pen editor's sample stroke is drawn at the size it has there.
class PageScales extends PagesShown {
  /// Logical pixels on screen per point of ink (a page is 800 wide), zoom
  /// included, on the page that fills most of [screen]; 1 without one.
  /// Reads laid out boxes, so call it while painting or after.
  double onScreen(Size screen) {
    var scale = 1.0;
    var most = 0.0;
    for (final page in contexts) {
      final box = page.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final shown = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ).intersect(Offset.zero & screen);
      if (shown.width <= 0 || shown.height <= 0) continue;
      final area = shown.width * shown.height;
      if (area <= most) continue;
      most = area;
      // Measured along the page's top edge, so a turned page counts too.
      final across =
          box.localToGlobal(Offset(box.size.width, 0)) -
          box.localToGlobal(Offset.zero);
      scale = across.distance / 800;
    }
    return scale;
  }
}
