import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/split_line.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  Future<ScoreMarks> pump(
    WidgetTester tester, {
    ScoreMarks? marks,
    int page = 0,
  }) async {
    marks ??= ScoreMarks.empty(1);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SizedBox(
            width: 600,
            height: 500,
            child: Stack(
              children: [
                SplitLine(marks: marks, page: page, scale: 1, pageCount: 3),
              ],
            ),
          ),
        ),
      ),
    );
    return marks;
  }

  testWidgets('tapping the gear dot opens the split menu', (tester) async {
    await pump(tester);
    await tester.tap(find.bySemanticsLabel('Split options'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1 split'), findsOneWidget);
  });

  testWidgets('holding or double-tapping the line opens nothing', (
    tester,
  ) async {
    await pump(tester);
    // On the line, between the dot and the grab tab.
    const onLine = Offset(300, 250);
    await tester.longPressAt(onLine);
    await tester.pumpAndSettle();
    await tester.tapAt(onLine);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(onLine);
    await tester.pumpAndSettle();
    expect(find.text('Page 1 split'), findsNothing);
  });

  testWidgets('dragging the grab tab moves the split', (tester) async {
    final marks = await pump(tester);
    final tab = find.byTooltip('Drag to move the split');
    await tester.drag(tab, const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(marks.splitOf(0), closeTo(0.66, 0.05));
    expect(marks.revision, 1);
  });

  testWidgets('a split being dragged is saved when its page goes', (
    tester,
  ) async {
    for (final next in [
      const SizedBox(),
      // The same place, with the next page.
      null,
    ]) {
      final marks = await pump(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.byTooltip('Drag to move the split')),
      );
      await finger.moveBy(const Offset(0, 30));
      await finger.moveBy(const Offset(0, 40));
      await tester.pump();
      expect(marks.revision, 0);
      final split = marks.splitOf(0);
      expect(split, greaterThan(0.55));
      if (next != null) {
        await tester.pumpWidget(next);
      } else {
        await pump(tester, marks: marks, page: 1);
      }
      expect(marks.revision, 1);
      await finger.moveBy(const Offset(0, 40));
      await finger.up();
      await tester.pump();
      expect(marks.splits, {0: split});
      expect(marks.revision, 1);
    }
  });
}
