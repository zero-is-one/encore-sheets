import 'dart:async';

import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/ensemble/ensemble_card.dart';
import 'package:encore_sheets/features/import/widgets/import_menu.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/pages/page_editor_screen.dart';
import 'package:encore_sheets/features/present/present_card.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/marks/crop_bar.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:encore_sheets/features/share/share_card.dart';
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
  final List<PdfPage> pages = [for (var i = 0; i < 3; i++) _Page()];
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

/// Tools locked by Restrictions, opened from the reader with the passcode:
/// only that one opens, and it locks again however it closes.
void main() {
  final r = Restrictions.shared;

  // Not pumpAndSettle: the reader can keep a frame scheduled.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpReader(WidgetTester tester) async {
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
    MidiHub.shared = MidiHub();
    // Its own clock would hide the toolbar during a test.
    ReaderPrefs.shared.autoHide = false;
    addTearDown(() => ReaderPrefs.shared.autoHide = true);
    void held() {}
    final score = sampleScores.first;
    final document = scoreDocumentRef(score).resolveListenable()
      ..addListener(held)
      ..setDocument(_Document());
    addTearDown(() => document.removeListener(held));
    r
      ..passcode = '1234'
      ..locked.addAll(Restriction.values);
    addTearDown(
      () => r
        ..closeAll()
        ..passcode = null
        ..locked.clear()
        ..wrongTries = 0
        ..waitUntil = null,
    );
    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: score)));
    await settle(tester);
  }

  Finder inBar(String name) => find.descendant(
    of: find.byType(ReaderTopBar),
    matching: find.byTooltip(name),
  );

  Future<void> code(WidgetTester tester) async {
    for (final k in const [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ]) {
      await tester.sendKeyEvent(k);
    }
    await settle(tester);
  }

  /// Opens [name] from the Tools menu with the passcode.
  Future<void> openTool(WidgetTester tester, String name) async {
    await tester.tap(inBar('More'));
    await settle(tester);
    await tester.tap(find.text(name).last);
    await settle(tester);
    expect(find.text('Passcode to open $name'), findsOneWidget);
    await code(tester);
  }

  Future<void> background(WidgetTester tester) async {
    const inactive = AppLifecycleState.inactive;
    const hidden = AppLifecycleState.hidden;
    for (final s in const [
      inactive,
      hidden,
      AppLifecycleState.paused,
      hidden,
      inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
  }

  /// Lets the reader's timers go.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  testWidgets('Share opens with the passcode, and only Share', (tester) async {
    await pumpReader(tester);
    await openTool(tester, 'Share');
    expect(find.byType(ShareCard), findsOneWidget);
    expect(r.opened, {LockedTool.share});

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(ShareCard), findsNothing);
    expect(r.opened, isEmpty);
    await openTool(tester, 'Ensemble');
    expect(find.byType(EnsembleCard), findsOneWidget);
    await leave(tester);
    expect(r.opened, isEmpty);
  });

  testWidgets('Cancel leaves the tool shut', (tester) async {
    await pumpReader(tester);
    await tester.tap(inBar('Annotate'));
    await settle(tester);
    expect(find.text('Passcode to open Annotate'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.byType(AnnotationToolbarLayer), findsNothing);
    expect(r.opened, isEmpty);
    await leave(tester);
  });

  testWidgets('Annotate locks when markup ends', (tester) async {
    await pumpReader(tester);
    await tester.tap(inBar('Annotate'));
    await settle(tester);
    await code(tester);
    expect(find.byType(AnnotationToolbarLayer), findsOneWidget);
    expect(r.opened, {LockedTool.annotate});
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(AnnotationToolbarLayer), findsNothing);
    expect(r.opened, isEmpty);
    await leave(tester);
  });

  testWidgets('a pedal only says the tool is locked', (tester) async {
    await pumpReader(tester);
    final pedal = MidiMessage.fromBytes([0x90, 60, 100]);
    MidiHub.shared.bindings[ReaderAction.openShare]!.add(pedal);
    MidiHub.shared.receive((device: 'a', bytes: [0x90, 60, 100]));
    await settle(tester);
    expect(find.textContaining('Passcode to open'), findsNothing);
    expect(find.text('Share is locked by Restrictions'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('Import asks as its menu opens, and locks as it shuts', (
    tester,
  ) async {
    await pumpReader(tester);
    await tester.tap(inBar('Import'));
    await settle(tester);
    expect(find.byType(ImportMenu), findsNothing);
    await code(tester);
    expect(find.byType(ImportMenu), findsOneWidget);
    expect(r.opened, {LockedTool.import});
    await tester.tap(inBar('Scores'));
    await settle(tester);
    expect(r.opened, isEmpty);
    await leave(tester);
  });

  testWidgets('the background shuts and locks what is open', (tester) async {
    await pumpReader(tester);
    await openTool(tester, 'Present');
    expect(find.byType(PresentCard), findsOneWidget);
    await background(tester);
    expect(find.byType(PresentCard), findsNothing);
    expect(r.opened, isEmpty);

    await openTool(tester, 'Crop');
    expect(find.byType(CropBar), findsOneWidget);
    await background(tester);
    expect(find.byType(CropBar), findsNothing);
    // Crop hid the toolbar: a tap on the page brings it back.
    await tester.tapAt(const Offset(600, 800));
    await settle(tester);

    await tester.tap(inBar('Annotate'));
    await settle(tester);
    await code(tester);
    await background(tester);
    expect(find.byType(AnnotationToolbarLayer), findsNothing);
    await leave(tester);
  });

  testWidgets('Crop for all pages is saved for all of them as it locks', (
    tester,
  ) async {
    await pumpReader(tester);
    final marks = ScoreMarks.of(sampleScores.first.id);
    marks.crops.clear();
    await openTool(tester, 'Crop');
    await tester.tap(find.text('All pages'));
    await settle(tester);
    await background(tester);
    expect(find.byType(CropBar), findsNothing);
    expect(marks.crops.keys, unorderedEquals([0, 1, 2]));
    expect(marks.crops.values.toSet(), hasLength(1));
    marks.crops.clear();
    await leave(tester);
  });

  testWidgets('Rearrange leaves after the background', (tester) async {
    await pumpReader(tester);
    await openTool(tester, 'Rearrange');
    expect(find.byType(PageEditorScreen), findsOneWidget);
    expect(r.opened, {LockedTool.rearrange});
    await background(tester);
    expect(find.byType(PageEditorScreen), findsNothing);
    expect(r.opened, isEmpty);
    await leave(tester);
  });
}
