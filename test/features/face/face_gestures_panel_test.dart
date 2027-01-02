import 'package:encore_sheets/features/face/face_gesture.dart';
import 'package:encore_sheets/features/face/face_settings.dart';
import 'package:encore_sheets/features/face/face_source.dart';
import 'package:encore_sheets/features/face/face_turner.dart';
import 'package:encore_sheets/features/face/ui/face_gestures_panel.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import 'fake_face_source.dart';

Future<void> _open(
  WidgetTester tester,
  FaceTurner turner, {
  Size? size,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size ?? const Size(1194, 834);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      locale: locale,
      home: Scaffold(
        body: FaceGesturesPanel(onClose: () {}, turner: turner),
      ),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeFaceSource source;
  late FaceSettings settings;
  late FaceTurner turner;

  setUp(() {
    source = FakeFaceSource();
    settings = FaceSettings();
    turner = FaceTurner(
      source: () => source,
      supported: true,
      settings: settings,
    );
  });

  testWidgets('off: a banner turns them on, then goes away', (tester) async {
    await _open(tester, turner);
    expect(find.text('Face gestures are off'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    // Nothing under the banner while off: no tabs, no gesture list.
    expect(find.text('Camera'), findsNothing);
    expect(find.text('Turn head right'), findsNothing);
    expect(source.starts, 0);

    await tester.tap(find.text('Turn on face gestures'));
    await _settle(tester);
    expect(settings.on, isTrue);
    expect(source.started, isTrue);
    expect(find.text('Face gestures are off'), findsNothing);
    expect(find.text('On'), findsOneWidget);
    expect(find.text('No gesture set yet'), findsOneWidget);
    expect(
      find.text(
        'Give a gesture an action. Until then the camera stays off while '
        'you read.',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('picking an action for the selected gesture', (tester) async {
    settings.on = true;
    await _open(tester, turner);
    await _settle(tester);
    // Turn head right is selected at first.
    await tester.tap(find.text('Nothing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next page').last);
    await tester.pumpAndSettle();
    expect(settings[FaceGesture.turnRight].action, ReaderAction.next);
    expect(find.text('1 gesture set'), findsOneWidget);
    expect(find.textContaining('Give a gesture an action'), findsNothing);

    await tester.tap(find.text('5'));
    await tester.pump();
    expect(settings[FaceGesture.turnRight].size, 5);
    expect(find.text('5 of 6'), findsOneWidget);

    // Another gesture: back to Nothing.
    await tester.tap(find.text('Smile'));
    await tester.pump();
    expect(find.text('Nothing'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('a refused camera explains how to allow it', (tester) async {
    source.failWith = FaceSourceError.denied;
    await _open(tester, turner);
    await tester.tap(find.text('Turn on face gestures'));
    await _settle(tester);
    expect(settings.on, isFalse);
    expect(find.text('Encore can’t use the camera'), findsOneWidget);
    expect(find.text('Open system settings'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('desktop says it needs a tablet, with no switch', (tester) async {
    final desktop = FaceTurner(
      source: () => source,
      supported: false,
      settings: settings,
    );
    await _open(tester, desktop);
    expect(find.text('Face gestures need a tablet'), findsOneWidget);
    expect(find.text('Turn on face gestures'), findsNothing);
    // Even if it was on (a synced setting): no tabs.
    settings.on = true;
    await _open(tester, desktop);
    expect(find.text('Gestures'), findsNothing);
    expect(find.text('Camera'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('portrait phone width: one column', (tester) async {
    settings.on = true;
    await _open(tester, turner, size: const Size(420, 900));
    await _settle(tester);
    expect(find.text('Turn head right'), findsWidgets);
    expect(find.text('Try it'.toUpperCase()), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  for (final (code, title) in [
    ('de', 'Gesichtsgesten'),
    ('pt', 'Gestos faciais'),
  ]) {
    testWidgets('long words fit a phone: $code', (tester) async {
      settings.on = true;
      await _open(
        tester,
        turner,
        size: const Size(375, 800),
        locale: Locale(code),
      );
      await _settle(tester);
      // Overflowing text fails the test by itself.
      final style = tester.widget<Text>(find.text(title)).style!;
      expect(
        tester.getSize(find.text(title)).height,
        lessThan(style.fontSize! * 2),
      );
      await tester.pumpWidget(const SizedBox());
      await _settle(tester);
    });
  }

  testWidgets('the Camera tab', (tester) async {
    settings.on = true;
    await _open(tester, turner);
    await _settle(tester);
    await tester.tap(find.text('Camera'));
    await tester.pump();
    await tester.tap(find.text('Processor'));
    await tester.pump();
    expect(settings.processing, FaceProcessing.cpu);
    expect(find.text('80 ms'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });
}
