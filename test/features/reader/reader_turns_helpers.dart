import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:flutter/services.dart';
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
class FakePage extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double height = 800;
  @override
  bool isLoaded = true;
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

class FakePdf extends Fake implements PdfDocument {
  FakePdf(int count) : pages = [for (var i = 0; i < count; i++) FakePage()];
  @override
  final List<FakePage> pages;
  bool disposed = false;
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async => disposed = true;
}

/// Opens [score] as [document], until the test ends.
void openPdf(Score score, PdfDocument document) {
  void keepOpen() {}
  final open = scoreDocumentRef(score).resolveListenable()
    ..addListener(keepOpen)
    ..setDocument(document);
  addTearDown(() => open.removeListener(keepOpen));
}

/// A reader in landscape on the first of [scores] (a setlist when there
/// are several, from [slot]), every display mode set by [display], and the
/// page locked with [perform].
Future<void> pumpReader(
  WidgetTester tester,
  List<Score> scores, {
  void Function(DisplayOptions o)? display,
  int slot = 0,
  bool perform = false,
}) async {
  // Where pdfrx caches, asked for as it starts.
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (_) async => Directory.systemTemp.path,
  );
  GoogleFonts.config.allowRuntimeFetching = false;
  tester.view.physicalSize = const Size(1200, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // Popovers are built ahead when idle; waiting for that, the test's
  // clock would never move on.
  final strategy = tester.binding.schedulingStrategy;
  tester.binding.schedulingStrategy = ({
    required priority,
    required scheduler,
  }) => true;
  addTearDown(() => tester.binding.schedulingStrategy = strategy);
  ReaderOnboarding.gestureGuideSeen = true;
  ReaderTabs.shared.reset();
  DisplayModes.reset();
  addTearDown(DisplayModes.reset);
  if (display != null) {
    for (final m in DisplayModes.all) {
      display(m.options);
    }
  }
  final several = scores.length > 1;
  await tester.pumpWidget(
    LocalizedApp(
      home: ReaderScreen(
        score: scores[slot],
        page: 0,
        setlist: several
            ? Setlist(
                id: 'turns',
                name: 'Turns',
                meta: '',
                scoreIds: [for (final s in scores) s.id],
              )
            : null,
        setlistSlot: several ? slot : null,
        perform: perform,
      ),
    ),
  );
  await settleReader(tester);
}

// Not pumpAndSettle: the reader can keep a frame scheduled.
Future<void> settleReader(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

ScoreView readerView(WidgetTester tester) =>
    tester.widget<ScoreView>(find.byType(ScoreView));

/// Takes the reader down, its timers with it.
Future<void> closeReader(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}
