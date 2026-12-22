import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/shared/shared_scores.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import 'shared_helpers.dart';

/// The reader going where the leader goes: the session is put in place by
/// hand, and there's no PDF engine, so only which score it opens counts.
void main() {
  testWidgets("opens the leader's version, and the kept copy after", (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(820, 1180);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(openLibrary);

    final mine = addScore('Mine');
    final store = SharedScores.shared..sessions.clear();
    final e = Ensemble.shared;
    Score shown() =>
        tester.widget<ReaderScreen>(find.byType(ReaderScreen)).score;

    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: mine)));
    await tester.pump();
    expect(shown().id, mine.id);

    final session = store.begin('s1', leader: 'Luke', keep: true);
    final entry = store.add(
      session,
      uid: 'theirs',
      key: 'k',
      hash: 'h',
      extraHash: 'x',
      meta: const {'title': 'Theirs', 'pages': 3},
      ink: const {},
      marks: const {},
    );
    SharedScores.pdfFile('h')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(pdfOf(100, 1));
    const at = (title: 'Theirs', uid: 'theirs', page: 2);
    e.update(() {
      e
        ..role = EnsembleRole.follow
        ..sessionId = 's1'
        ..reads = EnsembleReads.leaders
        ..state = at;
    });
    e.onLeaderMoved!(at);
    await tester.pump();
    await tester.pump();
    expect(shown().id, entry.id);
    expect(ReaderTabs.shared.current?.score?.title, 'Theirs');

    // The leader ends it while it's being read: it stays until then.
    await tester.runAsync(e.leave);
    await tester.pump();
    expect(shown().id, entry.id);
    expect(store.pending, session);
    final to = await tester.runAsync(() => store.keepAll(session));
    await tester.pump();
    await tester.pump();
    expect(shown().id, to![entry.id]);
    expect(Library.shared.byId(shown().id).title, 'Theirs');
    expect(store.sessions, isEmpty);

    await tester.pumpWidget(const SizedBox());
    // In real time: saves begun under the test's clock would never end.
    await tester.runAsync(closeLibrary);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a reader starts where the leader is only when it should', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(820, 1180);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(openLibrary);
    final score = addScore('Mine');
    final other = addScore('Other');
    final e = Ensemble.shared;

    /// Opens [s], left on page 3 before, and closes it: the page it was on.
    Future<int> startsOn(Score s) async {
      ReaderMemory.lastPage[s.id] = 2;
      await tester.pumpWidget(
        LocalizedApp(
          home: ReaderScreen(key: UniqueKey(), score: s),
        ),
      );
      await tester.pump();
      // Without a PDF the reader tells the session where it is only when
      // something about the session changes.
      e.update(() {});
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      return ReaderMemory.lastPage[s.id]!;
    }

    void leaderOn(int page, {required bool remote}) => e.update(() {
      e
        ..role = EnsembleRole.follow
        // Says no PDF: the same score by its uid.
        ..leaderVersion = 1
        ..leaderRemote = remote
        ..beenOnLeaders = false
        ..state = (title: score.title, uid: score.uid, page: page);
    });

    expect(score.uid, isNotEmpty);
    leaderOn(1, remote: false);
    expect(await startsOn(score), 1);
    expect(await startsOn(score), 1, reason: 'the state is where it is now');
    e.followsPages = false;
    expect(await startsOn(score), 2, reason: 'own page turns');
    e.followsPages = true;

    // The remote control's state is only what it opened.
    leaderOn(0, remote: true);
    expect(await startsOn(other), 2);
    expect(await startsOn(score), 0, reason: 'just opened');
    expect(await startsOn(score), 2, reason: 'back to it');

    await tester.runAsync(e.leave);
    await tester.runAsync(closeLibrary);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
