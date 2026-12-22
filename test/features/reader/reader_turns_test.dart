import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/reader_gestures.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/widgets/reader_popover_layer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../ensemble/ensemble_helpers.dart';
import 'reader_turns_helpers.dart';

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
    layer.does.onOpenPop(ReaderPop.practice);
    await settleReader(tester);
    expect(pop(), ReaderPop.practice);
    layer.at.practice.track.onCue!(3);
    await settleReader(tester);
    expect(page(tester), 2);
    expect(pop(), ReaderPop.practice);
    await closeReader(tester);
  });
}
