import 'dart:ui';

import 'package:encore_sheets/core/pdf/page_shape.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_page_space.dart';
import 'package:encore_sheets/features/reader/marks/page_space.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:flutter_test/flutter_test.dart';

const a4 = 210 / 297;
const landscape = 11 / 8.5;

InkItem _pen(List<Offset> points, {double width = 4}) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF000000),
  width: width,
  points: points,
);

void main() {
  // Page 0 Letter, 1 A4, 2 landscape.
  double aspectOf(int p) => const [letterAspect, a4, landscape][p];

  test('ink keeps where it showed on each page', () {
    const k = a4 / letterAspect;
    const left = (1 - k) / 2;
    final out = inkToPageSpace({
      0: [
        _pen(const [Offset(0.2, 0.3)]),
      ],
      1: [
        _pen(const [Offset(left, 0.4), Offset(0.5, 0.4)]),
      ],
      2: [
        _pen(const [Offset(0.5, 0.5)]),
      ],
    }, aspectOf);
    expect(out[0]!.single.points.single, const Offset(0.2, 0.3));
    final a = out[1]!.single;
    expect(a.points.first.dx, closeTo(0, 1e-12));
    expect(a.points.last.dx, closeTo(0.5, 1e-12));
    expect(a.width, closeTo(4 / k, 1e-9));
    expect(out[2]!.single.points.single, const Offset(0.5, 0.5));
  });

  test('marks move with their pages; zooms start again', () {
    final m = ScoreMarks.empty(1)
      ..sheetSpace = true
      ..crops[1] = const Rect.fromLTRB(0, 0.1, 1, 0.9)
      ..splits[2] = 0.5
      ..zooms[0] = const PageZoom(2, 0, 0);
    m.buttons.add(
      PageButton(
        page: 2,
        at: const Offset(0.5, 0.5),
        label: '',
        action: ButtonAction.page,
      ),
    );
    marksToPageSpace(m, aspectOf);
    // The A4 crop ran onto the paper either side: it stops at the page.
    expect(m.crops[1], const Rect.fromLTRB(0, 0.1, 1, 0.9));
    expect(m.splits[2], closeTo(0.5, 1e-12));
    expect(m.buttons.single.at, const Offset(0.5, 0.5));
    expect(m.zooms, isEmpty);
  });

  test('a landscape split moves with the page', () {
    final m = ScoreMarks.empty(1)..splits[2] = 0.4;
    marksToPageSpace(m, aspectOf);
    const k = letterAspect / landscape;
    expect(m.splits[2], closeTo((0.4 - (1 - k) / 2) / k, 1e-12));
  });

  test('marks saved before page shapes are marked to convert', () {
    final old = marksFromJson(1, const {'bookmarks': []});
    expect(old.sheetSpace, isTrue);
    final fresh = ScoreMarks.empty(1);
    final saved = marksToJson(fresh);
    expect(saved[pageSpaceKey], pageSpaceValue);
    expect(marksFromJson(1, saved).sheetSpace, isFalse);
    expect(marksToJson(old).containsKey(pageSpaceKey), isFalse);
  });

  test('saved stamps go to the Letter frame and back unchanged', () {
    final ink = [
      _pen(const [Offset(0.1, 0.2), Offset(0.3, 0.4)]),
    ];
    final there = inkToLetter(ink, landscape);
    expect(there.single.points.last.dx, 0.3);
    expect(
      there.single.points.last.dy,
      closeTo(0.4 * letterAspect / landscape, 1e-12),
    );
    final back = inkFromLetter(there, landscape);
    expect(back.single.points.last.dy, closeTo(0.4, 1e-12));
  });
}
