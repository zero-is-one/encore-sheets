import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/pdf/page_shapes.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart'
    show ScoreSort;
import 'package:encore_sheets/features/reader/browse/score_sort.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_gestures.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/widgets/autoscroll_transport.dart';
import 'package:encore_sheets/features/reader/widgets/reader_popover_layer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';
import '../ensemble/ensemble_helpers.dart';
import 'reader_turns_helpers.dart';

/// Opened with the size of its pages guessed; measured, they are twice as
/// tall.
class _Guessed extends FakePdf {
  _Guessed() : super(2) {
    for (final p in pages) {
      p.isLoaded = false;
    }
  }
  final measured = Completer<void>();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #loadPagesProgressively) {
      return super.noSuchMethod(invocation);
    }
    return measured.future.then((_) {
      for (final p in pages) {
        p
          ..height = 1600
          ..isLoaded = true;
      }
    });
  }
}

void main() {
  late Score a;
  late Score b;

  setUp(() {
    Library.shared = Library.sample();
    [a, b, ...] = sampleScores;
    // A PDF of its own: the samples share one.
    Library.bumpRevision(b.id);
  });

  int page(WidgetTester tester) => readerView(tester).page;
  void twoPagesOneByOne(DisplayOptions o) => o
    ..twoUp = true
    ..advance = PageAdvance.single;

  Future<void> next(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settleReader(tester);
  }

  testWidgets("the last page waits for the next piece's PDF, not the end", (
    tester,
  ) async {
    openPdf(a, FakePdf(3));
    await pumpReader(tester, [a, b], display: twoPagesOneByOne);
    await next(tester);
    expect(page(tester), 1);
    await next(tester);
    expect(find.text('End of setlist'), findsNothing);
    expect(page(tester), 1);
    // It opens: the turn goes on.
    for (var i = 0; i < 40 && page(tester) != 2; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await settleReader(tester);
    }
    expect(page(tester), 2);
    expect(find.text('End of setlist'), findsNothing);
    await closeReader(tester);
  });

  group('spreads through a setlist', () {
    late Score c;
    void spreads(DisplayOptions o) => o
      ..twoUp = true
      ..advance = PageAdvance.visible;
    PdfDocument? open(WidgetTester tester) => readerView(tester).document;

    setUp(() {
      c = sampleScores[2];
      Library.bumpRevision(c.id);
    });

    /// Real time for a PDF to open in, until [done].
    Future<void> opens(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 40 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await settleReader(tester);
      }
    }

    /// Every PDF asset waits, then can't be read.
    Completer<ByteData?> holdPdfs(WidgetTester tester) {
      final held = Completer<ByteData?>();
      var holding = true;
      addTearDown(() => holding = false);
      final assets = Platform.environment['UNIT_TEST_ASSETS']!;
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (message) async {
          final key = Uri.decodeFull(
            utf8.decode(message!.buffer.asUint8List()),
          );
          if (holding && key.endsWith('.pdf')) return held.future;
          return File('$assets/$key').readAsBytesSync().buffer.asByteData();
        },
      );
      return held;
    }

    bool facing(WidgetTester tester) => readerView(tester).nextPiece != null;

    testWidgets('a turn on an odd last page waits for the page beside it', (
      tester,
    ) async {
      final first = FakePdf(3);
      openPdf(a, first);
      await pumpReader(tester, [a, b], display: spreads);
      await next(tester);
      expect(page(tester), 2);
      await next(tester);
      expect(open(tester), first);
      await opens(tester, () => facing(tester));
      var rounds = 0;
      await opens(tester, () => rounds++ == 5);
      // Its first page shows beside the last one: that was the turn.
      expect(facing(tester), isTrue);
      expect(open(tester), first);
      expect(page(tester), 2);
      await next(tester);
      expect(open(tester), isNot(first));
      expect(page(tester), 1);
      await closeReader(tester);
    });

    testWidgets('turns queued while it waited each count once', (tester) async {
      final first = FakePdf(3);
      openPdf(a, first);
      await pumpReader(tester, [a, b], display: spreads);
      await next(tester);
      await next(tester);
      await next(tester);
      expect(open(tester), first);
      await opens(tester, () => open(tester) != first);
      expect(open(tester), isNot(first));
      expect(page(tester), 1);
      await closeReader(tester);
    });

    testWidgets('a next piece that will not open is passed over', (
      tester,
    ) async {
      final pdfs = holdPdfs(tester);
      final (first, last) = (FakePdf(3), FakePdf(4));
      openPdf(a, first);
      openPdf(c, last);
      await pumpReader(tester, [a, b, c], display: spreads);
      await next(tester);
      await next(tester);
      expect((open(tester), page(tester)), (first, 2));
      pdfs.complete(null);
      await opens(tester, () => facing(tester));
      var rounds = 0;
      await opens(tester, () => rounds++ == 5);
      // The piece after it shows beside the last page.
      expect(readerView(tester).nextPiece?.document, last);
      expect((open(tester), page(tester)), (first, 2));
      await next(tester);
      expect((open(tester), page(tester)), (last, 1));
      await closeReader(tester);
    });

    testWidgets('back into a piece not open yet lands on its last spread', (
      tester,
    ) async {
      final last = FakePdf(4);
      openPdf(b, last);
      await pumpReader(tester, [a, b], display: spreads, slot: 1);
      expect(open(tester), last);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await settleReader(tester);
      expect(open(tester), last);
      await opens(tester, () => open(tester) != last);
      final view = readerView(tester);
      expect(view.document, isNot(last));
      expect(view.page, view.document.pages.length - 2);
      await closeReader(tester);
    });

    testWidgets('back from the second piece reaches a first of one page', (
      tester,
    ) async {
      final (first, second) = (FakePdf(1), FakePdf(4));
      openPdf(a, first);
      openPdf(b, second);
      await pumpReader(tester, [a, b], display: spreads, slot: 1);
      expect(open(tester), second);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await settleReader(tester);
      expect(open(tester), first);
      expect(page(tester), 0);
      // Then it has run out.
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Start of setlist'), findsOneWidget);
      await closeReader(tester);
    });

    testWidgets('Continue into the next piece leaves the page as it is', (
      tester,
    ) async {
      openPdf(a, FakePdf(6));
      openPdf(b, FakePdf(3));
      await pumpReader(tester, [a, b], display: twoPagesOneByOne);
      ReaderPrefs.shared.gestures[ReaderGesture.hold] = ReaderAction.autoscroll;
      addTearDown(() => ReaderPrefs.shared.gestures.remove(ReaderGesture.hold));
      await next(tester);
      expect(page(tester), 1);
      readerView(tester).onGesture!(ReaderGesture.hold);
      await settleReader(tester);
      final transport = tester.widget<AutoscrollTransport>(
        find.byType(AutoscrollTransport),
      );
      transport.onNext!();
      await settleReader(tester);
      expect(
        tester
            .widget<AutoscrollTransport>(find.byType(AutoscrollTransport))
            .next,
        !transport.next,
      );
      expect(page(tester), 1);
      await closeReader(tester);
    });
  });

  testWidgets('auto-advance goes on after a jump while it waited', (
    tester,
  ) async {
    openPdf(a, FakePdf(3));
    await pumpReader(
      tester,
      [a, b],
      display: (o) => o
        ..twoUp = false
        ..halfTurns = false,
    );
    DisplayModes.live.pageSeconds = 1;
    // Its timer goes by real time, a fifth of a second at most a tick.
    Future<void> aPagesTime() async {
      for (var i = 0; i < 8; i++) {
        sleep(const Duration(milliseconds: 210));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    ReaderPrefs.shared.gestures[ReaderGesture.hold] = ReaderAction.autoscroll;
    addTearDown(() => ReaderPrefs.shared.gestures.remove(ReaderGesture.hold));
    Ensemble.shared.onCommand!(RemoteCommand.page, 2);
    await settleReader(tester);
    readerView(tester).onGesture!(ReaderGesture.hold);
    await tester.pump();
    // Its time on the last page is up; the next piece isn't open.
    await aPagesTime();
    expect(page(tester), 2);
    Ensemble.shared.onCommand!(RemoteCommand.page, 0);
    await settleReader(tester);
    expect(page(tester), 0);
    await aPagesTime();
    expect(page(tester), greaterThan(0));
    await closeReader(tester);
  });

  testWidgets('markup opened by hand stays when the stylus lifts', (
    tester,
  ) async {
    openPdf(a, FakePdf(3));
    await pumpReader(tester, [a]);
    AnnotationToolbarLayer bar() =>
        tester.widget(find.byType(AnnotationToolbarLayer));

    // By the stylus: it ends a moment after the lift.
    readerView(tester)
      ..onAnnotate()
      ..onStylusMarkup!();
    await tester.pump();
    bar().session!.onStylusUp!();
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(AnnotationToolbarLayer), findsNothing);

    // By the stylus, ended with Done just after a lift; then by hand.
    readerView(tester)
      ..onAnnotate()
      ..onStylusMarkup!();
    await tester.pump();
    bar().session!.onStylusUp!();
    bar().onDone();
    await tester.pump();
    readerView(tester).onAnnotate();
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(AnnotationToolbarLayer), findsOneWidget);
    bar().session!.onStylusUp!();
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(AnnotationToolbarLayer), findsOneWidget);
    await closeReader(tester);
  });

  testWidgets('a closed reader lets go of the session and the tabs', (
    tester,
  ) async {
    openPdf(a, FakePdf(3));
    openPdf(b, FakePdf(3));
    await pumpReader(tester, [a]);
    final first = Ensemble.shared.onLeaderMoved;
    expect(first, isNotNull);

    // Replaced by another: the session's callbacks are the new one's.
    await tester.pumpWidget(
      LocalizedApp(
        home: ReaderScreen(key: UniqueKey(), score: b),
      ),
    );
    await settleReader(tester);
    final second = Ensemble.shared.onLeaderMoved;
    expect(second, isNotNull);
    expect(second, isNot(first));

    await closeReader(tester);
    expect(Ensemble.shared.onLeaderMoved, isNull);
    expect(Ensemble.shared.drawPage, isNull);
    // ignore: invalid_use_of_protected_member
    expect(Ensemble.shared.hasListeners, isFalse);
  });

  testWidgets('leading a spread, a jump in Scroll view goes to its page', (
    tester,
  ) async {
    final leader = Ensemble.shared;
    final follower = Ensemble.separate(timing: quick, finder: nowhere);
    addTearDown(follower.dispose);
    openPdf(a, FakePdf(8));
    await tester.runAsync(() async {
      await leader.lead();
      await follower.join(
        leader.code!,
        addresses: ['127.0.0.1'],
        port: leader.port,
      );
      follower
        ..spread = true
        ..report(
          PeerStatus(
            name: '',
            portrait: true,
            title: a.title,
            uid: a.uid,
            page: 0,
            pages: 8,
          ),
        );
      await until(() => leader.leadsSpread, 'a spread');
    });
    await pumpReader(
      tester,
      [a],
      display: (o) => o
        ..twoUp = false
        ..continuous = true,
    );
    expect(leader.leadsSpread, isTrue);
    leader.onCommand!(RemoteCommand.page, 5);
    await settleReader(tester);
    expect(page(tester), 5);
    await closeReader(tester);
    await tester.runAsync(() async {
      await follower.leave();
      await leader.leave();
    });
  });

  testWidgets('scrolling: a piece takes its real size once measured', (
    tester,
  ) async {
    PageShapes.reset();
    addTearDown(PageShapes.reset);
    final next = _Guessed();
    openPdf(a, FakePdf(1));
    openPdf(b, next);
    await pumpReader(
      tester,
      [a, b],
      display: (o) => o
        ..twoUp = false
        ..continuous = true,
    );
    double end() => tester
        .stateList<ScrollableState>(
          find.descendant(
            of: find.byType(ScoreView),
            matching: find.byType(Scrollable),
          ),
        )
        .first
        .position
        .maxScrollExtent;
    final guessed = end();
    next.measured.complete();
    await settleReader(tester);
    // Its two pages are 1200 wide: 1600 tall as guessed, 3200 really.
    expect(end(), closeTo(guessed + 3200, 1));
    await closeReader(tester);
  });

  testWidgets('back through the library lands on the last page', (
    tester,
  ) async {
    GeneralSettings.shared.flip = FlipScores.library;
    addTearDown(GeneralSettings.shared.reset);
    final all = [...Library.shared.visibleScores];
    sortScores(all, ScoreSort.title);
    Library.bumpRevision(all[1].id);
    openPdf(all[0], FakePdf(4));
    openPdf(all[1], FakePdf(3));
    await pumpReader(
      tester,
      [all[1]],
      display: (o) => o
        ..twoUp = false
        ..halfTurns = false,
    );
    int shown() =>
        tester.widget<ReaderScreen>(find.byType(ReaderScreen)).score.id;
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await settleReader(tester);
    expect((shown(), page(tester)), (all[0].id, 3));
    await next(tester);
    expect((shown(), page(tester)), (all[1].id, 0));
    await closeReader(tester);
  });

  testWidgets('scrolling, half a page back from the top goes to the score '
      'before', (tester) async {
    GeneralSettings.shared.flip = FlipScores.library;
    addTearDown(GeneralSettings.shared.reset);
    final all = [...Library.shared.visibleScores];
    sortScores(all, ScoreSort.title);
    Library.bumpRevision(all[1].id);
    openPdf(all[0], FakePdf(4));
    openPdf(all[1], FakePdf(3));
    ScoreMarks.of(all[1].id).buttons
      ..clear()
      ..add(
        PageButton(
          page: 0,
          at: const Offset(0.5, 0.2),
          label: 'Half back',
          action: ButtonAction.halfBack,
        ),
      );
    addTearDown(() => ScoreMarks.forget(all[1].id));
    await pumpReader(tester, [all[1]], display: (o) => o.continuous = true);
    int shown() =>
        tester.widget<ReaderScreen>(find.byType(ReaderScreen)).score.id;
    // Further down it goes back half a screen.
    final view = tester.state<ScoreViewState>(find.byType(ScoreView));
    expect(view.scrollBy(0.2), isTrue);
    await tester.pump();
    await tester.tap(find.text('Half back'));
    await settleReader(tester);
    expect(shown(), all[1].id);
    await tester.tap(find.text('Half back'));
    await settleReader(tester);
    expect(shown(), all[0].id);
    await closeReader(tester);
  });

  testWidgets("a track's page cue leaves the open popover open", (
    tester,
  ) async {
    openPdf(a, FakePdf(3));
    await pumpReader(tester, [a]);
    ReaderPop? pop() => tester
        .widget<ReaderPopoverLayer>(
          find.byType(ReaderPopoverLayer, skipOffstage: false),
        )
        .open;
    final layer = tester.widget<ReaderPopoverLayer>(
      find.byType(ReaderPopoverLayer, skipOffstage: false),
    );
    await tester.tap(find.byTooltip('Practice tools'));
    await settleReader(tester);
    expect(pop(), ReaderPop.practice);
    layer.at.practice.track.onCue!(3);
    await settleReader(tester);
    expect(page(tester), 2);
    expect(pop(), ReaderPop.practice);
    await closeReader(tester);
  });
}
