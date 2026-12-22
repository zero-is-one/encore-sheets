import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ensemble/ensemble_helpers.dart';
import 'reader_turns_helpers.dart';

/// Leading an Ensemble spread: another device shows the page beside this
/// one, and the two act as one spread.
void main() {
  late Score a;
  late Score b;
  final leader = Ensemble.shared;
  late Ensemble follower;

  setUp(() {
    Library.shared = Library.sample();
    [a, b, ...] = sampleScores;
    Library.bumpRevision(b.id);
    InputBindings.shared.bind(ReaderAction.jumpOrTurn, LogicalKeyboardKey.keyJ);
  });
  tearDown(
    () => InputBindings.shared.unbind(
      ReaderAction.jumpOrTurn,
      LogicalKeyboardKey.keyJ,
    ),
  );

  int page(WidgetTester tester) => readerView(tester).page;
  void onePage(DisplayOptions o) => o
    ..twoUp = false
    ..halfTurns = false;

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await settleReader(tester);
  }

  void sits(Ensemble e, {required bool right}) => e.report(
    PeerStatus(name: '', spread: true, right: right, title: a.title),
  );

  /// A follower joins, showing the page on the [right] or the left.
  Future<void> join(WidgetTester tester, {bool right = true}) async {
    follower = Ensemble.separate(finder: nowhere);
    addTearDown(follower.dispose);
    await tester.runAsync(() async {
      if (leader.role != EnsembleRole.lead) await leader.lead();
      await joinVia(follower, leader, leader.port!);
      follower
        ..spread = true
        ..rightPage = right;
      sits(follower, right: right);
      await until(() => leader.leadsSpread, 'a spread');
    });
  }

  Future<void> close(WidgetTester tester) async {
    await closeReader(tester);
    await tester.runAsync(() async {
      await follower.leave();
      await leader.leave();
    });
  }

  /// This score's one link: from [from] back to the first page.
  void repeatAt(int from) => ScoreMarks.of(a.id).links
    ..clear()
    ..add(JumpLink(label: '1', from: from, at: const Offset(0.8, 0.9), to: 0));

  testWidgets('Jump or turn follows a link on the page beside', (tester) async {
    repeatAt(3);
    openPdf(a, FakePdf(8));
    await join(tester);
    await pumpReader(tester, [a], display: onePage);
    await press(tester, LogicalKeyboardKey.keyJ);
    expect(page(tester), 2);
    // Page 4 shows on the other device.
    await press(tester, LogicalKeyboardKey.keyJ);
    expect(page(tester), 0);
    await close(tester);
  });

  testWidgets('a page on the left counts, not one on the right', (
    tester,
  ) async {
    repeatAt(3);
    openPdf(a, FakePdf(8));
    await join(tester, right: false);
    await pumpReader(tester, [a], display: onePage);
    await press(tester, LogicalKeyboardKey.keyJ);
    await press(tester, LogicalKeyboardKey.keyJ);
    expect(page(tester), 4);
    await press(tester, LogicalKeyboardKey.keyJ);
    expect(page(tester), 0);
    await close(tester);
  });

  testWidgets("the other device's Jump or turn is decided here", (
    tester,
  ) async {
    repeatAt(1);
    openPdf(a, FakePdf(8));
    await join(tester);
    await pumpReader(tester, [a], display: onePage);
    Future<void> turn(int dir, [ReaderAction? by]) async {
      await tester.runAsync(() async {
        follower.turnSpread(dir, action: by?.name);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await settleReader(tester);
      // The slide began in real time, and ends there.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await settleReader(tester);
    }

    // An older version only says which way.
    await turn(1);
    expect(page(tester), 2);
    await turn(-1);
    expect(page(tester), 0);
    // The link starts beside this page: followed, not turned past.
    await turn(1, ReaderAction.jumpOrTurn);
    expect(page(tester), 0);
    await close(tester);
  });

  testWidgets('no half turns while another device shows the next page', (
    tester,
  ) async {
    openPdf(a, FakePdf(8));
    await pumpReader(
      tester,
      [a],
      display: (o) => o
        ..twoUp = false
        ..turnBy = TurnBy.half,
    );
    await press(tester, LogicalKeyboardKey.pageDown);
    expect((page(tester), readerView(tester).layout.half), (0, true));
    // Joining half-way through a turn, with the reader open.
    await join(tester);
    await settleReader(tester);
    expect(readerView(tester).leadsSpread, isTrue);
    expect(readerView(tester).layout.halfView, isFalse);
    expect(readerView(tester).layout.half, isFalse);
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(page(tester), 2);
    await close(tester);
  });

  testWidgets("the next piece's page is drawn once its PDF opens", (
    tester,
  ) async {
    openPdf(a, FakePdf(1));
    await join(tester);
    await pumpReader(tester, [a, b], display: onePage);
    final drawn = <int>[];
    leader.drawPage = (page) async {
      drawn.add(page);
      return null;
    };
    await settleReader(tester);
    expect(drawn, isEmpty);
    openPdf(b, FakePdf(3));
    await settleReader(tester);
    expect(drawn, [1]);
    await close(tester);
  });
}
