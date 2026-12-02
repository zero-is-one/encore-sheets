import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:encore_sheets/features/reader/score_view/page_shadow.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The page and what's drawn around it, as pixels (and the image width).
Future<(ByteData, int)> _shot(WidgetTester tester, Widget page) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(100),
            child: page,
          ),
        ),
      ),
    ),
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final shot = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return (bytes!, image.width);
  });
  return shot!;
}

void main() {
  testWidgets('looks like the blurred box shadow it replaces', (tester) async {
    // Tests draw box shadows solid unless told not to.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    const sheet = SizedBox(
      width: 300,
      height: 390,
      child: ColoredBox(color: Colors.white),
    );
    final (ours, width) = await _shot(tester, const PageShadow(child: sheet));
    final (theirs, _) = await _shot(
      tester,
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(3),
          boxShadow: const [
            BoxShadow(
              color: Color(0x73000000),
              blurRadius: 40,
              offset: Offset(0, 14),
            ),
          ],
        ),
        child: sheet,
      ),
    );
    int grey(ByteData b, int x, int y) => b.getUint8((y * width + x) * 4);

    // Below, beside, above and at a corner of the page, near and far.
    final points = [
      for (final d in [4, 20, 50, 80]) ...[
        (250, 490 + d), // below
        (400 + d, 300), // right
        (100 - d, 300), // left
        (250, 100 - d), // above
        (400 + d, 490 + d), // bottom-right corner
      ],
    ];
    for (final (x, y) in points) {
      expect(
        (grey(ours, x, y) - grey(theirs, x, y)).abs(),
        lessThanOrEqualTo(8),
        reason: 'at ($x, $y)',
      );
    }
    // And it is a shadow: dark just below the page.
    expect(grey(ours, 250, 494), lessThan(220));
  });
}
