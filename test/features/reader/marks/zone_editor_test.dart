import 'dart:async';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/zone_box.dart';
import 'package:encore_sheets/features/reader/marks/zone_editor.dart';
import 'package:encore_sheets/features/reader/marks/zone_editor_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A page that never finishes drawing.
class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  bool get isLoaded => true;
  @override
  PdfPageRotation get rotation => PdfPageRotation.none;
  @override
  int get pageNumber => 1;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      switch (invocation.memberName) {
        #render => Completer<PdfImage?>().future,
        #loadLinks => Future<List<PdfLink>>.value(const []),
        _ => super.noSuchMethod(invocation),
      };
}

class _Document extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = [_Page(), _Page()];
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

/// The zone editor on the first page of a score, whose zones are [zones].
Future<ScoreMarks> _open(WidgetTester tester, List<Rect> zones) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  Library.shared = Library.sample();
  ScoreMarks.clearCache();
  final score = Library.shared.scores.first;
  void keepOpen() {}
  final document = scoreDocumentRef(score).resolveListenable()
    ..addListener(keepOpen)
    ..setDocument(_Document());
  addTearDown(() => document.removeListener(keepOpen));
  final marks = ScoreMarks.of(score.id)..zones[0] = [...zones];
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: ZoneEditor(score: score, marks: marks, page: 0, onClose: () {}),
      ),
    ),
  );
  await tester.pump();
  return marks;
}

void main() {
  testWidgets('Undo after deleting a zone puts it back, also once Reset has '
      'found the systems again', (tester) async {
    const top = Rect.fromLTWH(0.1, 0.1, 0.8, 0.2);
    const bottom = Rect.fromLTWH(0.1, 0.5, 0.8, 0.2);
    final marks = await _open(tester, const [top, bottom]);
    tester.widget<ZoneBox>(find.byType(ZoneBox).first).onDelete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(marks.zones[0], [bottom]);
    // As Reset does ([ScoreMarks.redetectPage]).
    marks
      ..zones[0] = [const Rect.fromLTWH(0, 0, 1, 1)]
      ..changed();
    await tester.pump();
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(marks.zones[0], [top, bottom]);
    expect(find.byType(ZoneBox), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('Turning the page, letting go of the zone or closing ends a '
      'resize, which is saved', (tester) async {
    const zone = Rect.fromLTWH(0.1, 0.1, 0.8, 0.2);
    const other = Rect.fromLTWH(0.2, 0.6, 0.6, 0.2);
    for (final leave in ['page', 'other', 'close']) {
      final marks = await _open(tester, [zone, if (leave == 'other') other]);
      marks.zones[1] = [other];
      Finder selected() =>
          find.byWidgetPredicate((w) => w is ZoneBox && w.selected);
      Future<TestGesture> dragBottom() async {
        await tester.tap(find.byType(ZoneBox).first);
        await tester.pump();
        final box = tester.getRect(selected()).deflate(ZoneBox.reach);
        final finger = await tester.startGesture(
          Offset(box.left + box.width * 0.3, box.bottom + 8),
        );
        await finger.moveBy(const Offset(0, 30));
        await tester.pump();
        return finger;
      }

      final finger = await dragBottom();
      final resized = marks.zones[0]!.first;
      expect(resized.bottom, greaterThan(zone.bottom));
      final before = marks.revision;
      switch (leave) {
        case 'page':
          tester.widget<ZoneEditorBar>(find.byType(ZoneEditorBar)).onPage(1);
          // Before the handle is gone.
          await finger.moveBy(const Offset(0, 10));
        case 'other':
          tester.widget<ZoneBox>(find.byType(ZoneBox).first).onTap();
        case 'close':
          await tester.pumpWidget(const SizedBox());
      }
      await tester.pump();
      expect(marks.revision, before + 1);
      await finger.up();
      await tester.pump();
      expect(marks.zones[0]!.first, resized);
      expect(marks.zones[1], [other]);
      if (leave == 'page') {
        final next = await dragBottom();
        await next.up();
        await tester.pump();
        final z = marks.zones[1]!.single;
        expect(z.topLeft, other.topLeft);
        expect(z.width, other.width);
        expect(z.bottom, greaterThan(other.bottom));
        expect(marks.zones[0], [resized]);
      }
      if (leave == 'other') expect(selected(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    }
  });

  testWidgets('A zone touching the next one resizes from anywhere on its '
      'edge, and the edge stays under the finger', (tester) async {
    const top = Rect.fromLTWH(0.1, 0.1, 0.8, 0.2);
    const bottom = Rect.fromLTWH(0.1, 0.3, 0.8, 0.2);
    final marks = await _open(tester, const [top, bottom]);
    await tester.tap(find.byType(ZoneBox).first);
    await tester.pump();
    final box = tester.getRect(
      find.byWidgetPredicate((w) => w is ZoneBox && w.selected),
    );
    final zone = box.deflate(ZoneBox.reach);
    final pageHeight = zone.height / 0.2;

    // Off the square in the middle, and on the neighbour's side.
    final finger = await tester.startGesture(
      Offset(zone.left + zone.width * 0.3, zone.bottom + 8),
    );
    // Far past the smallest size, then back to a little above the start.
    await finger.moveBy(Offset(0, -zone.height * 2));
    await tester.pump();
    await finger.moveBy(Offset(0, zone.height * 2 - pageHeight * 0.05));
    await tester.pump();
    await finger.up();
    await tester.pump();

    expect(marks.zones[0]!.first.top, top.top);
    expect(marks.zones[0]!.first.bottom, closeTo(0.25, 0.001));
    expect(marks.zones[0]!.last, bottom);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('two fingers spread a zone by opposite corners', (tester) async {
    const zone = Rect.fromLTWH(0.3, 0.3, 0.4, 0.4);
    final marks = await _open(tester, const [zone]);
    await tester.tap(find.byType(ZoneBox).first);
    await tester.pump();
    final box = tester
        .getRect(find.byType(ZoneBox).first)
        .deflate(ZoneBox.reach);
    final a = await tester.startGesture(box.topLeft, pointer: 31);
    final b = await tester.startGesture(box.bottomRight, pointer: 32);
    for (var i = 0; i < 4; i++) {
      await a.moveBy(const Offset(-10, -10));
      await b.moveBy(const Offset(10, 10));
      await tester.pump();
    }
    final spread = marks.zones[0]!.single;
    expect(spread.left, lessThan(zone.left - 0.02));
    expect(spread.top, lessThan(zone.top - 0.02));
    expect(spread.right, greaterThan(zone.right + 0.02));
    expect(spread.bottom, greaterThan(zone.bottom + 0.02));
    await a.up();
    await b.up();
    await tester.pump();
    expect(marks.zones[0]!.single, spread);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
