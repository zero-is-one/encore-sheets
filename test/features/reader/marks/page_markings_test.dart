import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_painter.dart';
import 'package:encore_sheets/features/reader/marks/page_markings.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _id = 3;

InkItem _stroke(double x) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF111111),
  width: 2,
  points: [Offset(x, 0.1), Offset(x + 0.1, 0.2)],
);

Future<void> _pump(WidgetTester tester, {int page = 0}) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: SizedBox(
        width: 85,
        height: 110,
        child: PageMarkings(scoreId: _id, document: null, page: page),
      ),
    ),
  ),
);

/// The ink items the layer paints.
List<InkItem> _painted(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(InkLayer),
      matching: find.byType(CustomPaint),
    ),
  );
  return (paint.painter! as InkPainter).items;
}

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
  });

  testWidgets('draws the page\'s ink and no other page\'s', (tester) async {
    ScoreInk.of(_id)
      ..add(0, _stroke(0.1))
      ..add(0, _stroke(0.3))
      ..add(1, _stroke(0.5));
    await _pump(tester);
    expect(_painted(tester), hasLength(2));
    await _pump(tester, page: 1);
    expect(_painted(tester), hasLength(1));
  });

  testWidgets('shows ink added while it is up', (tester) async {
    await _pump(tester);
    expect(_painted(tester), isEmpty);
    ScoreInk.of(_id).add(0, _stroke(0.1));
    await tester.pump();
    expect(_painted(tester), hasLength(1));
  });

  testWidgets('paints boxes cut out of the music in the paper', (tester) async {
    ScoreMarks.of(_id).cuts
        .add((page: 0, rect: const Rect.fromLTWH(0.1, 0.2, 0.5, 0.25)));
    await _pump(tester);
    final box = find.byWidgetPredicate(
      (w) => w is ColoredBox && w.color == Paper.white.color,
    );
    expect(box, findsOneWidget);
    expect(tester.getSize(box), const Size(42.5, 27.5));
  });

  testWidgets('music cut and not pasted is off the page until it’s put back', (
    tester,
  ) async {
    const box = (page: 0, rect: Rect.fromLTWH(0.1, 0.2, 0.5, 0.25));
    await _pump(tester);
    final cut = find.byWidgetPredicate(
      (w) => w is ColoredBox && w.color == Paper.white.color,
    );
    ScoreMarks.of(_id).cutPrinted(box);
    await tester.pump();
    expect(cut, findsOneWidget);
    ScoreMarks.takeBackCut(_id, box);
    await tester.pump();
    await tester.pump();
    expect(cut, findsNothing);
  });
}
