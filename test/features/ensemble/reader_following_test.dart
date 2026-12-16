import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/shared/shared_scores.dart';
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
}
