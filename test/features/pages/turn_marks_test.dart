import 'dart:io';
import 'dart:ui';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:encore_sheets/features/pages/page_editor_model.dart';
import 'package:encore_sheets/features/pages/turn_marks.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../import/msb_fixture.dart' show fixturePdf;

Matcher _near(Offset at) => within<Offset>(
  distance: 1e-6,
  from: at,
  distanceFunction: (a, b) => (a - b).distance,
);

void main() {
  const letter = 612 / 792;

  InkItem item(InkKind kind, List<Offset> points, {String text = ''}) =>
      InkItem(
        kind: kind,
        layer: 0,
        color: const Color(0xFF000000),
        width: 20,
        points: points,
        text: text,
      );

  test('points follow the page round', () {
    const p = Offset(0.2, 0.1);
    expect(turnPoint(p, 1), _near(const Offset(0.9, 0.2)));
    expect(turnPoint(p, 2), _near(const Offset(0.8, 0.9)));
    expect(turnPoint(p, 3), _near(const Offset(0.1, 0.8)));
    var round = p;
    for (var i = 0; i < 4; i++) {
      round = turnPoint(round, 1);
    }
    expect(round, _near(p));
  });

  test('turned ink keeps its size on paper, and text its middle', () {
    final [stroke, text] = turnInk(
      [
        item(InkKind.pen, const [Offset(0.1, 0.1), Offset(0.5, 0.1)]),
        item(InkKind.text, const [Offset(0.2, 0.3)], text: 'Slow'),
      ],
      1,
      letter,
    );
    expect(stroke.points.last, _near(const Offset(0.9, 0.5)));
    // The page is 792 wide now, not 612.
    expect(stroke.width * 792, closeTo(20 * 612, 1e-6));
    final before = item(InkKind.text, const [
      Offset(0.2, 0.3),
    ], text: 'Slow').boundsOn(letter);
    expect(
      text.boundsOn(1 / letter).center,
      within<Offset>(
        distance: 0.002,
        from: turnPoint(before.center, 1),
        distanceFunction: (a, b) => (a - b).distance,
      ),
    );
  });

  test('a stamp of plain words keeps its middle, as text does', () {
    InkItem rit() =>
        item(InkKind.stamp, const [Offset(0.2, 0.3)], text: 'rit.');
    final [turned] = turnInk([rit()], 1, letter);
    expect(
      turned.boundsOn(1 / letter).center,
      within<Offset>(
        distance: 0.002,
        from: turnPoint(rit().boundsOn(letter).center, 1),
        distanceFunction: (a, b) => (a - b).distance,
      ),
    );
  });

  test(
    'marks and ink stay on the music of a page turned in Rearrange',
    () async {
      await pdfrxInitialize();
      final tmp = await Directory.systemTemp.createTemp('encore-turn-');
      await AppStorage.init(dir: tmp);
      await Library.load();
      addTearDown(() async {
        await AppStorage.flush();
        await Library.close();
        AppStorage.reset();
        ScoreInk.clearCache();
        ScoreMarks.clearCache();
        await tmp.delete(recursive: true);
      });
      final s = await Library.shared.importPdf(
        await fixturePdf(2),
        fileName: 'Waltz.pdf',
      );
      const line = [Offset(0.1, 0.1), Offset(0.5, 0.1)];
      ScoreInk.of(s.id)
        ..add(0, item(InkKind.pen, line))
        ..add(1, item(InkKind.pen, line));
      ScoreMarks.of(s.id)
        ..crops[0] = const Rect.fromLTRB(0.1, 0.2, 0.9, 0.7)
        ..crops[1] = const Rect.fromLTRB(0.1, 0.2, 0.9, 0.7)
        ..splits[0] = 0.4
        ..links.add(JumpLink(label: '1', from: 0, at: line.first, to: 1))
        ..changed();

      final model = PageEditorModel(pageCount: 2, scoreTitle: s.title);
      addTearDown(model.dispose);
      model
        ..toggle(model.pages.first.id)
        ..rotateSelected(1);
      await savePageEdits(s, model, {});

      final ink = ScoreInk.of(s.id);
      expect(ink.on(0).single.points.first, _near(const Offset(0.9, 0.1)));
      expect(ink.on(1).single.points, line);
      final marks = ScoreMarks.of(s.id);
      final crop = marks.crops[0]!;
      expect(crop.topLeft, _near(const Offset(0.3, 0.1)));
      expect(crop.bottomRight, _near(const Offset(0.8, 0.9)));
      expect(marks.crops[1], const Rect.fromLTRB(0.1, 0.2, 0.9, 0.7));
      expect(marks.splits, isEmpty);
      expect(marks.links.single.at, _near(const Offset(0.9, 0.1)));
      expect(marks.links.single.landing, const Offset(0.08, 0.1));
    },
  );

  test('a bookmark whose last page goes ends on the last one left', () {
    final marks = ScoreMarks.empty(99)
      ..bookmarks.add(
        Bookmark(
          title: 'Trio',
          start: 2,
          end: 5,
          color: const Color(0xFF000000),
        ),
      )
      ..remapPages([0, 1, 2, 3, 4, 6]);
    expect((marks.bookmarks.single.start, marks.bookmarks.single.end), (2, 4));
  });
}
