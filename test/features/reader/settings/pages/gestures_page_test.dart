import 'package:encore_sheets/features/reader/reader_gestures.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/gestures_page.dart';
import 'package:encore_sheets/features/reader/settings/pages/zone_diagram.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('tapping the centre zone does not move the rows below', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: GesturesPage())),
      ),
    );
    final row = find.text('Tap zones turn pages');
    final before = tester.getTopLeft(row).dy;

    await tester.tapAt(tester.getCenter(find.byType(ZoneDiagram)));
    await tester.pump();
    expect(
      find.textContaining('The centre always shows').hitTestable(),
      findsOneWidget,
    );
    expect(tester.getTopLeft(row).dy, before);
  });

  testWidgets('a gesture row opens a menu that sets its action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gestures = ReaderPrefs.shared.gestures;
    final markup = ReaderPrefs.shared.markupGestures;
    addTearDown(() {
      gestures
        ..clear()
        ..addAll(ReaderGesture.defaults);
      markup
        ..clear()
        ..addAll(MarkupAction.defaults);
    });
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: GesturesPage())),
      ),
    );
    Future<void> pick(
      String gesture,
      String action, {
      bool markingUp = false,
    }) async {
      final row = find.text(gesture);
      await tester.tap(markingUp ? row.last : row.first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(action).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(action).last);
      await tester.pumpAndSettle();
    }

    await pick('Tap with three fingers', 'Next score');
    expect(gestures[ReaderGesture.threeFingerTap], ReaderAction.nextScore);
    expect(find.text('Next score'), findsOneWidget);

    // A tool sits under its group, which opens in the menu.
    await tester.tap(find.text('Hold with two fingers').first);
    await tester.pumpAndSettle();
    expect(find.text('Tuner'), findsNothing);
    await tester.ensureVisible(find.text('Open a tool'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open a tool'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tuner'));
    await tester.pumpAndSettle();
    expect(gestures[ReaderGesture.twoFingerHold], ReaderAction.openTuner);
    expect(find.text('Open a tool'), findsNothing, reason: 'the menu closed');

    // With one of its tools set, the group starts open.
    await tester.tap(find.text('Hold with two fingers').first);
    await tester.pumpAndSettle();
    expect(find.text('Piano'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await pick('Touch and hold', 'Nothing');
    expect(gestures.containsKey(ReaderGesture.hold), isFalse);

    await pick('Tap with three fingers', 'Redo', markingUp: true);
    expect(markup[ReaderGesture.threeFingerTap], MarkupAction.redo);
    expect(gestures[ReaderGesture.threeFingerTap], ReaderAction.nextScore);
  });
}
