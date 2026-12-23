import 'dart:async';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_dock.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_layout.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/undo_outline.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/back_pill.dart';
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

final _document = _Document();

InkItem _line(double y) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF000000),
  width: 2,
  points: [Offset(0.2, y), Offset(0.8, y)],
);

void main() {
  late ScoreInk ink;

  // Not pumpAndSettle: the reader can keep a frame scheduled.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  ScoreView view(WidgetTester tester) =>
      tester.widget<ScoreView>(find.byType(ScoreView));

  /// Opens a score on 0-based [page], marking up, seen in [mode].
  Future<void> open(
    WidgetTester tester, {
    required int page,
    ViewMode mode = ViewMode.pages,
  }) async {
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
    RailPrefs.shared.fromJson(const {});
    final options = DisplayModes.resolve(inSetlist: false);
    void show({required bool twoUp, required bool scroll}) => options
      ..twoUp = twoUp
      ..continuous = scroll;
    show(twoUp: mode == ViewMode.twoUp, scroll: mode == ViewMode.scroll);
    addTearDown(() => show(twoUp: false, scroll: false));
    final score = sampleScores.first;
    void keepOpen() {}
    final document = scoreDocumentRef(score).resolveListenable()
      ..addListener(keepOpen)
      ..setDocument(_document);
    addTearDown(() => document.removeListener(keepOpen));
    await tester.pumpWidget(
      LocalizedApp(
        home: ReaderScreen(score: score, page: page),
      ),
    );
    await settle(tester);
    await tester.tap(find.byTooltip('Annotate').first);
    await settle(tester);
    expect(find.byType(AnnotationToolbarLayer), findsOneWidget);
  }

  Future<void> tapUndo(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Undo'));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 8));
    expect(tester.takeException(), isNull);
  }

  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    ink = ScoreInk.of(sampleScores.first.id);
  });

  testWidgets('undo turns to the page it changes; more keep the way back, '
      'and the pill returns', (tester) async {
    ink
      ..add(1, _line(0.2))
      ..add(2, _line(0.2))
      ..add(2, _line(0.4));
    await open(tester, page: 4);

    await tapUndo(tester);
    // One tap: turned there, and undone.
    expect(view(tester).page, 2);
    expect(ink.on(2), hasLength(1));
    expect(find.byTooltip('Back to p. 5'), findsOneWidget);
    expect(find.byType(UndoOutline), findsOneWidget);

    await tapUndo(tester);
    expect(view(tester).page, 2);
    await tapUndo(tester);
    expect(view(tester).page, 1);
    expect(ink.on(1), isEmpty);
    expect(find.byTooltip('Back to p. 5'), findsOneWidget);

    await tester.tap(find.byType(BackPill));
    await settle(tester);
    expect(view(tester).page, 4);
    expect(find.byType(BackPill), findsNothing);

    // Redo does the same, from the keyboard too.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(view(tester).page, 1);
    expect(ink.on(1), hasLength(1));
    expect(find.byTooltip('Back to p. 5'), findsOneWidget);
    // The outline goes by itself.
    await tester.pump(UndoOutline.shown);
    await tester.pump();
    expect(find.byType(UndoOutline), findsNothing);
    await close(tester);
  });

  testWidgets('undoing back to the starting page drops the pill', (
    tester,
  ) async {
    ink
      ..add(4, _line(0.2))
      ..add(2, _line(0.2));
    await open(tester, page: 4);
    await tapUndo(tester);
    expect(view(tester).page, 2);
    await tapUndo(tester);
    expect(view(tester).page, 4);
    expect(find.byType(BackPill), findsNothing);
    await close(tester);
  });

  testWidgets('a change on either page of a spread moves nothing', (
    tester,
  ) async {
    ink
      ..add(4, _line(0.2))
      ..add(5, _line(0.2));
    await open(tester, page: 4, mode: ViewMode.twoUp);
    expect(view(tester).twoUp, isTrue);
    await tapUndo(tester);
    await tapUndo(tester);
    expect(ink.isEmpty, isTrue);
    expect(view(tester).page, 4);
    expect(find.byType(BackPill), findsNothing);
    await close(tester);
  });

  testWidgets('Scroll: a page partly on screen stays put, one out of sight '
      'is scrolled to', (tester) async {
    ink
      ..add(8, _line(0.2))
      ..add(4, _line(0.1));
    await open(tester, page: 3, mode: ViewMode.scroll);
    final state = tester.state<ScoreViewState>(find.byType(ScoreView));
    // Pages are 1600 tall here: go half-way between two.
    state.scrollBy(0.5);
    await settle(tester);
    expect(state.pageOnScreen(3), isTrue);
    expect(state.pageOnScreen(4), isTrue);
    expect(state.pageOnScreen(8), isFalse);

    await tapUndo(tester);
    expect(ink.on(4), isEmpty);
    expect(state.pageOnScreen(3), isTrue);
    expect(find.byType(BackPill), findsNothing);

    await tapUndo(tester);
    expect(state.pageOnScreen(8), isTrue);
    expect(state.pageOnScreen(3), isFalse);
    expect(find.byType(BackPill), findsOneWidget);
    await close(tester);
  });

  AnnotationSession session(WidgetTester tester) => tester
      .widget<AnnotationToolbarLayer>(find.byType(AnnotationToolbarLayer))
      .session!;

  testWidgets('Delete leaves chosen ink alone once its page turned away', (
    tester,
  ) async {
    ink.add(4, _line(0.2));
    await open(tester, page: 4);
    session(tester).selectPlaced(4, {0});
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settle(tester);
    expect(view(tester).page, 5);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await settle(tester);
    expect(ink.on(4), hasLength(1));
    expect(session(tester).inkSelection, isEmpty);
    await close(tester);
  });

  testWidgets('Two pages: ink stays chosen while its page shows', (
    tester,
  ) async {
    ink.add(5, _line(0.2));
    await open(tester, page: 4, mode: ViewMode.twoUp);
    session(tester).selectPlaced(5, {0});
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await settle(tester);
    expect(ink.on(5), isEmpty);
    await close(tester);
  });

  testWidgets('Scroll: ink stays chosen until its page is out of sight', (
    tester,
  ) async {
    ink
      ..add(3, _line(0.9))
      ..add(3, _line(0.8));
    await open(tester, page: 3, mode: ViewMode.scroll);
    final state = tester.state<ScoreViewState>(find.byType(ScoreView));
    session(tester).selectPlaced(3, {0});
    state.scrollBy(0.6);
    await settle(tester);
    expect(state.pageOnScreen(3), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await settle(tester);
    expect(ink.on(3), hasLength(1));

    session(tester).selectPlaced(3, {0});
    state.scrollBy(0.6);
    await settle(tester);
    expect(state.pageOnScreen(3), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await settle(tester);
    expect(ink.on(3), hasLength(1));
    await close(tester);
  });

  testWidgets('the pill keeps clear of the rail at every edge', (tester) async {
    const area = Size(800, 1000);
    tester.view.physicalSize = area;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const insets = EdgeInsets.all(12);
    for (final direction in TextDirection.values) {
      for (final edge in RailEdge.values) {
        for (final along in [0.0, 0.5, 1.0]) {
          final flat = edge.axis == Axis.horizontal;
          await tester.pumpWidget(
            CustomMultiChildLayout(
              delegate: RailLayout(
                at: edge.at(along),
                axis: edge.axis,
                insets: insets,
                textDirection: direction,
              ),
              children: [
                LayoutId(
                  id: RailLayout.pill,
                  child: const SizedBox(
                    key: Key('pill'),
                    width: 90,
                    height: 48,
                  ),
                ),
                LayoutId(
                  id: RailLayout.rail,
                  child: SizedBox(
                    key: const Key('rail'),
                    width: flat ? 700 : 60,
                    height: flat ? 60 : 900,
                  ),
                ),
              ],
            ),
          );
          final pill = tester.getRect(find.byKey(const Key('pill')));
          final rail = tester.getRect(find.byKey(const Key('rail')));
          final why = '$direction $edge $along: $pill $rail';
          expect(pill.overlaps(rail.inflate(8)), isFalse, reason: why);
          expect(
            insets.deflateRect(Offset.zero & area).intersect(pill),
            pill,
            reason: why,
          );
        }
      }
    }
  });
}
