import 'package:encore_sheets/features/face/face_gesture.dart';
import 'package:encore_sheets/features/face/face_settings.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/page_turners_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(InputBindings.shared.restoreDefaults);
  tearDown(InputBindings.shared.restoreDefaults);

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: PageTurnersPage())),
      ),
    );
    await tester.pump();
  }

  testWidgets('each action is one line: two keys, then a count', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Press a pedal or key'), findsOneWidget);
    // Next page has →, ↓, PgDn, Space and Enter: the first two, then +3.
    expect(find.text('+3'), findsOneWidget);
    expect(find.text('PgDn'), findsNothing);
    expect(find.text('+1'), findsOneWidget);
  });

  testWidgets('pressing a key shows its action; Change moves it', (
    tester,
  ) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(find.text('PgDn'), findsOneWidget);
    expect(find.text('Next page'), findsNWidgets(2));

    await tester.tap(find.text('Change'));
    await tester.pump();
    expect(find.text('What should PgDn do?'), findsOneWidget);
    // The picker sits above the action list.
    await tester.tap(find.text('Go to the last page').first);
    await tester.pump();
    final keys = InputBindings.shared.keys;
    expect(keys[ReaderAction.scoreEnd], [LogicalKeyboardKey.pageDown]);
    expect(
      keys[ReaderAction.next],
      isNot(contains(LogicalKeyboardKey.pageDown)),
    );

    await tester.tap(find.text('Remove'));
    await tester.pump();
    expect(keys[ReaderAction.scoreEnd], isEmpty);
    expect(find.text('Not set'), findsOneWidget);
  });

  testWidgets('a key can open a tool, from its group', (tester) async {
    await open(tester);
    expect(find.text('Tuner'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    await tester.pump();
    await tester.tap(find.text('Set'));
    await tester.pump();
    // The picker's group chip sits above the list's line.
    await tester.tap(find.text('Open a tool').first);
    await tester.pump();
    await tester.tap(find.text('Tuner'));
    await tester.pump();
    final keys = InputBindings.shared.keys;
    expect(keys[ReaderAction.openTuner], [LogicalKeyboardKey.f8]);

    // In the list, the group's line opens to show it.
    await tester.tap(find.text('Open a tool'));
    await tester.pump();
    expect(find.text('Tuner'), findsNWidgets(2));
    expect(find.text('F8'), findsNWidgets(2));
  });

  testWidgets('a face gesture shows on its action and can move', (
    tester,
  ) async {
    final face = FaceSettings.shared;
    addTearDown(() => face.fromJson(const {}));
    face.update(() => face[FaceGesture.smile].action = ReaderAction.controls);
    await open(tester);
    // Closed line: the gesture's cap, named by its tooltip.
    expect(find.byTooltip('Smile'), findsOneWidget);

    await tester.tap(find.text('Show / hide controls'));
    await tester.pump();
    expect(find.text('Smile'), findsOneWidget);
    await tester.tap(find.text('Face gesture…'));
    await tester.pump();
    await tester.tap(find.text('Wink left eye'));
    await tester.pump();
    expect(face[FaceGesture.winkLeft].action, ReaderAction.controls);

    // Tapping a gesture chip removes it.
    await tester.tap(find.text('Smile'));
    await tester.pump();
    expect(face[FaceGesture.smile].action, isNull);
  });

  testWidgets('open a line to bind and remove keys', (tester) async {
    await open(tester);
    await tester.tap(find.text('Show / hide controls'));
    await tester.pump();
    await tester.tap(find.text('Bind…'));
    await tester.pump();
    expect(find.text('Press a pedal or key…'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump();
    final keys = InputBindings.shared.keys;
    expect(keys[ReaderAction.controls], [LogicalKeyboardKey.keyC]);

    await tester.tap(find.text('C'));
    await tester.pump();
    expect(keys[ReaderAction.controls], isEmpty);
  });
}
