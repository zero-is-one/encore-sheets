import 'dart:async';

import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/marks/crop_bar.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/open_reader.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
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

/// Leaving Crop: only Cancel drops the changes; Escape (and the action
/// that opens Crop) saves them as Done does, with Undo.
void main() {
  // Not pumpAndSettle: the reader can keep a frame scheduled.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ScoreMarks> pumpReader(WidgetTester tester) async {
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
    ReaderPrefs.shared.autoHide = false;
    addTearDown(() => ReaderPrefs.shared.autoHide = true);
    void held() {}
    final score = sampleScores.first;
    final document = scoreDocumentRef(score).resolveListenable()
      ..addListener(held)
      ..setDocument(_Document());
    addTearDown(() => document.removeListener(held));
    final marks = ScoreMarks.of(score.id);
    marks.angles.clear();
    marks.crops.clear();
    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: score)));
    await settle(tester);
    return marks;
  }

  Future<void> openCrop(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(ReaderTopBar),
        matching: find.byTooltip('More'),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Crop').last);
    await settle(tester);
    expect(find.byType(CropBar), findsOneWidget);
  }

  /// Straightens the page a little, as dragging the slider does.
  Future<void> straighten(WidgetTester tester) async {
    final slider = find.descendant(
      of: find.byType(CropBar),
      matching: find.byType(Slider),
    );
    await tester.drag(slider, const Offset(30, 0));
    await settle(tester);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 8));
  }

  testWidgets('Escape saves the changes, with Undo', (tester) async {
    final marks = await pumpReader(tester);
    await openCrop(tester);
    await straighten(tester);
    expect(marks.angles, isEmpty, reason: 'not saved while cropping');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(CropBar), findsNothing);
    expect(marks.angles[0], isNot(0));
    expect(find.text('Crop saved for page 1'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(marks.angles, isEmpty);
    await leave(tester);
  });

  testWidgets('closing the app saves the changes', (tester) async {
    final marks = await pumpReader(tester);
    await openCrop(tester);
    await straighten(tester);
    await UnsavedWork.saveAll();
    expect(marks.angles[0], isNot(0));
    await settle(tester);
    expect(find.byType(CropBar), findsNothing);
    await leave(tester);
  });

  testWidgets('another score opening in its place saves the changes', (
    tester,
  ) async {
    final marks = await pumpReader(tester);
    await openCrop(tester);
    await straighten(tester);
    var told = 0;
    marks.addListener(() => told++);
    replaceReader(
      tester.element(find.byType(CropBar)),
      sampleScores[1],
      instant: true,
    );
    await settle(tester);
    expect(marks.angles[0], isNot(0));
    expect(told, 1);
    await leave(tester);
  });

  testWidgets('Cancel leaves without saving', (tester) async {
    final marks = await pumpReader(tester);
    await openCrop(tester);
    await straighten(tester);

    await tester.tap(
      find.descendant(of: find.byType(CropBar), matching: find.text('Cancel')),
    );
    await settle(tester);
    expect(find.byType(CropBar), findsNothing);
    expect(marks.angles, isEmpty);
    expect(find.textContaining('Crop saved'), findsNothing);
    await leave(tester);
  });

  testWidgets('Escape with nothing changed just closes', (tester) async {
    final marks = await pumpReader(tester);
    await openCrop(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(CropBar), findsNothing);
    expect(marks.angles, isEmpty);
    expect(find.textContaining('Crop saved'), findsNothing);
    await leave(tester);
  });

  testWidgets('a turn by key goes on cropping the page turned to', (
    tester,
  ) async {
    final marks = await pumpReader(tester);
    await openCrop(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settle(tester);
    await straighten(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(marks.angles.keys, [1]);
    await leave(tester);
  });

  group('pages changed while cropping:', () {
    final id = sampleScores.first.id;

    Future<ScoreMarks> cropping(WidgetTester tester) async {
      final marks = await pumpReader(tester);
      await openCrop(tester);
      await straighten(tester);
      return marks;
    }

    testWidgets('Crop closes and saves nothing', (tester) async {
      final marks = await cropping(tester);
      Library.bumpRevision(id);
      marks.remapPages([2, 0, 1]);
      await tester.pump();
      expect(find.byType(CropBar), findsNothing);
      expect(marks.angles, isEmpty);
      await leave(tester);
    });

    testWidgets('nor does Done, before the reader has heard', (tester) async {
      final marks = await cropping(tester);
      Library.bumpRevision(id);
      tester.widget<CropBar>(find.byType(CropBar)).onDone();
      await settle(tester);
      expect(find.byType(CropBar), findsNothing);
      expect(marks.angles, isEmpty);
      expect(find.textContaining('Crop saved'), findsNothing);
      await leave(tester);
    });
  });

  testWidgets('Undo leaves the crops alone once the pages changed', (
    tester,
  ) async {
    final marks = await pumpReader(tester);
    marks.angles[0] = 1;
    await openCrop(tester);
    await straighten(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    Library.bumpRevision(sampleScores.first.id);
    marks.remapPages([2, 0, 1]);
    await tester.pump();
    final now = {...marks.angles};
    expect(now.keys, contains(1));
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(marks.angles, now);
    await leave(tester);
  });

  testWidgets('markup does not open over Crop', (tester) async {
    await pumpReader(tester);
    await openCrop(tester);
    final pedal = MidiMessage.fromBytes([0x90, 60, 100]);
    MidiHub.shared.bindings[ReaderAction.markup]!.add(pedal);
    MidiHub.shared.receive((device: 'a', bytes: [0x90, 60, 100]));
    await settle(tester);
    expect(find.byType(AnnotationToolbarLayer), findsNothing);
    expect(find.byType(CropBar), findsOneWidget);
    await leave(tester);
  });

  testWidgets('several pages cropped in one go: it says how many', (
    tester,
  ) async {
    final marks = await pumpReader(tester);
    // It opens where the test before left it.
    while (tester.widget<ScoreView>(find.byType(ScoreView)).page > 0) {
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await settle(tester);
    }
    await openCrop(tester);
    await straighten(tester);
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await settle(tester);
      await straighten(tester);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(marks.angles, hasLength(3));
    expect(find.text('Crop saved for 3 pages'), findsOneWidget);
    await leave(tester);
  });
}
