import 'package:encore_sheets/features/reader/score_preview/page_scrubber.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<List<int>> pump(WidgetTester tester) async {
    final shown = <int>[];
    var page = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: StatefulBuilder(
                builder: (context, setState) => PageScrubber(
                  page: page,
                  count: 10,
                  onPage: (p) => setState(() {
                    page = p;
                    shown.add(p);
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return shown;
  }

  testWidgets('tapping and dragging along the bar picks pages', (tester) async {
    final shown = await pump(tester);
    final box = tester.getRect(find.byType(PageScrubber));
    await tester.tapAt(Offset(box.left + 0.75 * box.width, box.center.dy));
    expect(shown.last, 7);
    await tester.pump();

    final drag = await tester.startGesture(
      Offset(box.left + 10, box.center.dy),
    );
    await drag.moveBy(const Offset(30, 0));
    await drag.moveTo(Offset(box.right - 2, box.center.dy));
    await drag.up();
    await tester.pump();
    expect(shown, containsAllInOrder([7, 0, 9]));
  });

  testWidgets('moving a mouse over the bar scrubs', (tester) async {
    final shown = await pump(tester);
    final box = tester.getRect(find.byType(PageScrubber));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset(box.left + 5, box.top - 40));
    await mouse.moveTo(Offset(box.left + 0.45 * box.width, box.center.dy));
    await tester.pump();
    expect(shown.last, 4);
    await mouse.removePointer();
  });
}
