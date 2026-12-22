import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/logbook/practice_log.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  testWidgets('time with the app in the back is no practice', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Library.shared = Library.sample();
    ReaderTabs.shared.reset();
    final log = PracticeLog.shared..enabled = true;
    addTearDown(() => log.enabled = false);
    // The states in between too, as the system sends them.
    void app(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    app([AppLifecycleState.resumed]);
    final score = sampleScores.first;
    await tester.pumpWidget(LocalizedApp(home: ReaderScreen(score: score)));

    // Six times 20 s away and 10 s back: each half minute ends with the app
    // in front.
    await tester.pump(const Duration(seconds: 5));
    for (var i = 0; i < 6; i++) {
      app(away);
      await tester.pump(const Duration(seconds: 20));
      app([...away.reversed.skip(1), AppLifecycleState.resumed]);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
    }
    await tester.pumpWidget(const SizedBox());
    final played = log.days(days: 1).single.items;
    // 65 s, not three minutes.
    expect(played.singleWhere((e) => e.id == 's${score.id}').minutes, 1);
  });

  testWidgets('time under another whole screen is no practice', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Library.shared = Library.sample();
    ReaderTabs.shared.reset();
    final log = PracticeLog.shared..enabled = true;
    addTearDown(() => log.enabled = false);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final score = sampleScores[1];
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(
        navigatorKey: nav,
        home: ReaderScreen(score: score),
      ),
    );
    await tester.pump(const Duration(seconds: 65));
    nav.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()))
        .ignore();
    // The way there.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    for (var i = 0; i < 11; i++) {
      await tester.pump(const Duration(seconds: 30));
    }
    nav.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 65));
    await tester.pumpWidget(const SizedBox());
    final played = log.days(days: 1).single.items;
    // Not seven minutes.
    expect(played.singleWhere((e) => e.id == 's${score.id}').minutes, 2);
  });
}
