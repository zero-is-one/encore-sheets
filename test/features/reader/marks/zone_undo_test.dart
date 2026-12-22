import 'dart:async';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/zone_box.dart';
import 'package:encore_sheets/features/reader/marks/zone_editor.dart';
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
  final List<PdfPage> pages = [_Page()];
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

void main() {
  testWidgets('Undo after deleting a zone puts it back, also once Reset has '
      'found the systems again', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    Library.shared = Library.sample();
    ScoreMarks.clearCache();
    final score = Library.shared.scores.first;
    void keepOpen() {}
    final document = scoreDocumentRef(score).resolveListenable()
      ..addListener(keepOpen)
      ..setDocument(_Document());
    addTearDown(() => document.removeListener(keepOpen));
    const top = Rect.fromLTWH(0.1, 0.1, 0.8, 0.2);
    const bottom = Rect.fromLTWH(0.1, 0.5, 0.8, 0.2);
    final marks = ScoreMarks.of(score.id)..zones[0] = [top, bottom];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ZoneEditor(score: score, marks: marks, page: 0, onClose: () {}),
        ),
      ),
    );
    await tester.pump();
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
}
