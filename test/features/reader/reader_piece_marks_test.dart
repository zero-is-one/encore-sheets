import 'dart:async';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';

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
  final List<PdfPage> pages = [for (var i = 0; i < 10; i++) _Page()];
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

void main() {
  testWidgets('Scroll view: a button on the previous piece, showing above '
      'this one, runs on its own page', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final strategy = tester.binding.schedulingStrategy;
    tester.binding.schedulingStrategy = ({
      required priority,
      required scheduler,
    }) => true;
    addTearDown(() => tester.binding.schedulingStrategy = strategy);
    ReaderOnboarding.gestureGuideSeen = true;
    ReaderTabs.shared.reset();
    Library.shared = Library.sample();
    final options = DisplayModes.resolve(inSetlist: true)..continuous = true;
    addTearDown(() => options.continuous = false);
    final setlist = sampleSetlists.first;
    final pieces = setlist.scores;
    void keepOpen() {}
    for (final s in pieces) {
      final document = scoreDocumentRef(s).resolveListenable()
        ..addListener(keepOpen)
        ..setDocument(_Document());
      addTearDown(() => document.removeListener(keepOpen));
    }
    final buttons = ScoreMarks.of(pieces[0].id).buttons;
    final button = PageButton(
      page: 9,
      at: const Offset(0.5, 0.9),
      label: 'Here',
      action: ButtonAction.note,
      value: 'Breathe',
    );
    buttons.add(button);
    addTearDown(() => buttons.remove(button));

    // Not pumpAndSettle: the reader can keep a frame scheduled.
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    ScoreView view() => tester.widget<ScoreView>(find.byType(ScoreView));

    await tester.pumpWidget(
      LocalizedApp(
        home: ReaderScreen(
          score: pieces[1],
          setlist: setlist,
          setlistSlot: 1,
          page: 0,
        ),
      ),
    );
    await settle();
    // Back a little: the end of the first piece shows over this one.
    final drag = await tester.startGesture(const Offset(300, 700));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await drag.up();
    await settle();
    expect(view().scrollRun!.index, 1);

    await tester.tap(find.text('Here'));
    await settle();
    expect(view().scrollRun!.index, 0);
    expect(view().page, 9);
    expect(find.text('Breathe'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 8));
  });
}
