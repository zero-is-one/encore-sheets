import 'dart:convert';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/pages/turn_marks.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/printed_paste.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../ensemble/shared_helpers.dart';

const _id = 3;
const _box = Rect.fromLTRB(0.1, 0.23, 0.7, 0.31);

InkItem _stroke(double x) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF111111),
  width: 2,
  points: [Offset(x, 0.1), Offset(x + 0.1, 0.2)],
);

PastedMusic _paste({double y = 0.5}) =>
    PastedMusic(from: 0, rect: _box, page: 1, at: Offset(0.2, y));

/// Printed music pasted is a step of the ink's undo.
void main() {
  late ScoreInk ink;
  ScoreMarks marks() => ScoreMarks.of(_id);

  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    ink = ScoreInk.of(_id);
  });

  test('a paste and its cut are undone and redone together, in turn with '
      'the ink', () {
    ink.add(0, _stroke(0.1));
    marks().cutPrinted((page: 0, rect: _box));
    pasteWithUndo(ink, marks(), _paste());
    ink.add(1, _stroke(0.3));
    expect(marks().cuts, hasLength(1));

    expect(ink.undo()!.page, 1);
    expect(ink.on(1), isEmpty);
    expect(marks().pastes, hasLength(1));

    final change = ink.undo()!;
    expect(change.page, 1);
    expect(change.spot!.topLeft, const Offset(0.2, 0.5));
    expect(marks().pastes, isEmpty);
    expect(marks().cuts, isEmpty);
    expect(ink.on(0), hasLength(1));

    ink.redo();
    expect(marks().pastes, hasLength(1));
    expect(marks().cuts, hasLength(1));
    ink.redo();
    expect(ink.on(1), hasLength(1));
    expect(ink.canRedo, isFalse);

    ink
      ..undo()
      ..undo()
      ..undo();
    expect(ink.on(0), isEmpty);
    expect(ink.canUndo, isFalse);
  });

  test('a change joined to the last step leaves the paste a step', () {
    ink.add(1, _stroke(0.1));
    pasteWithUndo(ink, marks(), _paste());
    ink.setPage(1, [_stroke(0.2)], join: true);
    ink
      ..undo()
      ..undo();
    expect(marks().pastes, isEmpty);
    expect(ink.on(1), hasLength(1));
  });

  test('a page edit forgets the steps, and turned ink can’t be unturned', () {
    pasteWithUndo(ink, marks(), _paste());
    ink.remapPages([1, 0]);
    marks().remapPages([1, 0]);
    expect(ink.canUndo, isFalse);
    expect(marks().pastes.single.page, 0);

    ink.add(0, _stroke(0.1));
    turnScoreInk(ink, [0], [1], [0.75]);
    expect(ink.canUndo, isFalse);
  });

  test('marks sync replaced: undo works on the new ones, or goes on to the '
      'step before when the paste is gone', () async {
    await openLibrary();
    addTearDown(closeLibrary);
    final id = addScore('Waltz').id;
    final ink = ScoreInk.of(id)..add(0, _stroke(0.1));
    ScoreMarks marks() => ScoreMarks.of(id);
    marks().cutPrinted((page: 0, rect: _box));
    pasteWithUndo(ink, marks(), _paste());
    pasteWithUndo(ink, marks(), _paste(y: 0.7));
    final old = marks();

    // Another device split the page, and took the second paste out.
    final synced =
        jsonDecode(jsonEncode(marksToJson(old))) as Map<String, Object?>;
    (synced['pastes']! as List).removeLast();
    AppStorage.write('marks/$id', {
      ...synced,
      'splits': {'0': 0.3},
    });
    ScoreMarks.clearCache();
    expect(marks(), isNot(same(old)));

    expect(ink.undo()!.page, 1);
    expect(marks().pastes, isEmpty);
    expect(marks().cuts, isEmpty);
    expect(marks().splitOf(0), 0.3);
    expect(ink.on(0), hasLength(1));
    ink.redo();
    expect(marks().pastes, hasLength(1));
    expect(ink.canRedo, isFalse);
  });

  testWidgets('Copy, Cut and Cancel can be tapped wherever the box is', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final width in [400.0, 90.0]) {
      final s = AnnotationSession()
        ..ink = ink
        ..tool = AnnotationTool.select
        ..printed = true;
      await tester.pumpWidget(
        LocalizedApp(
          home: Material(
            child: Center(
              child: SizedBox(
                key: ValueKey(width),
                width: width,
                height: 500,
                child: AnnotationCanvas(
                  session: s,
                  ink: ink,
                  marks: marks(),
                  page: 0,
                ),
              ),
            ),
          ),
        ),
      );
      final page = tester.getRect(find.byType(AnnotationCanvas));
      Future<void> box() async {
        await tester.dragFrom(
          page.topRight + const Offset(-2, 100),
          const Offset(-40, 60),
        );
        await tester.pump();
      }

      await box();
      for (final f in [find.text('Copy'), find.text('Cut')]) {
        expect(page.contains(tester.getCenter(f)), isTrue);
      }
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pump();
      expect(s.selection, isNull);
      await box();
      await tester.tap(find.text('Cut'));
      await tester.pump();
      expect(s.cutWaiting, isTrue);
      s.undo();
      await tester.pumpWidget(const SizedBox());
      s.dispose();
    }
  });

  testWidgets('cut, paste and undo on the page; a cut not pasted yet is what '
      'Undo takes back', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    ink.add(0, _stroke(0.1));
    final s = AnnotationSession()
      ..ink = ink
      ..tool = AnnotationTool.select
      ..printed = true;
    await tester.pumpWidget(
      LocalizedApp(
        home: Material(
          child: Center(
            child: SizedBox(
              width: 400,
              height: 500,
              child: AnnotationCanvas(
                session: s,
                ink: ink,
                marks: marks(),
                page: 0,
              ),
            ),
          ),
        ),
      ),
    );
    final o = tester.getTopLeft(find.byType(AnnotationCanvas));
    Future<void> cut() async {
      await tester.dragFrom(o + const Offset(40, 100), const Offset(250, 60));
      await tester.pump();
      await tester.tap(find.text('Cut'));
      await tester.pump();
    }

    await cut();
    expect(s.cutWaiting, isTrue);
    s.undo();
    await tester.pump();
    expect(marks().cutting, isNull);
    expect(s.copied, isNull);
    expect(ink.on(0), hasLength(1));

    await cut();
    await tester.tapAt(o + const Offset(100, 400));
    await tester.pump();
    expect(marks().pastes, hasLength(1));
    expect(marks().cuts, hasLength(1));
    s.undo();
    expect(marks().pastes, isEmpty);
    expect(marks().cuts, isEmpty);
    expect(ink.on(0), hasLength(1));
    s.dispose();
  });
}
