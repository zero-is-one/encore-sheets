import 'package:encore_sheets/features/face/face_gestures.dart';
import 'package:encore_sheets/features/face/face_source.dart';
import 'package:encore_sheets/features/face/face_turner.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/face_gestures_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';
import '../../../face/fake_face_source.dart';

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const LocalizedApp(
      home: Scaffold(body: SingleChildScrollView(child: FaceGesturesPage())),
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
  late FaceTurns prefs;

  setUp(() {
    source = FakeFaceSource();
    prefs = FaceTurns();
    FaceTurner.shared = FaceTurner(
      source: () => source,
      supported: true,
      prefs: prefs,
    );
  });

  testWidgets('start asks for the camera, then shows the live readout', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('Camera off'), findsOneWidget);
    expect(source.starts, 0);

    await tester.tap(find.text('Start face gestures'));
    await _settle(tester);
    expect(prefs.on, isTrue);
    expect(source.started, isTrue);
    expect(find.text('● Watching · no face'), findsOneWidget);

    source
      ..send(const FaceMeasurement(yaw: 0))
      ..send(const FaceMeasurement(yaw: -35));
    await tester.pump();
    expect(find.text('● Face found'), findsOneWidget);
    expect(find.text('Last: next'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'Gesture 88%, turns at 55%')),
      findsOneWidget,
    );

    await tester.tap(find.text('Stop face gestures'));
    await _settle(tester);
    expect(prefs.on, isFalse);
    expect(source.started, isFalse);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('refused access explains how to allow it', (tester) async {
    source.failWith = FaceSourceError.denied;
    await _open(tester);
    await tester.tap(find.text('Start face gestures'));
    await _settle(tester);
    expect(prefs.on, isFalse);
    expect(find.textContaining('Camera access is off'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('desktop shows a note instead of Start', (tester) async {
    FaceTurner.shared = FaceTurner(
      source: () => source,
      supported: false,
      prefs: prefs,
    );
    await _open(tester);
    expect(find.text('Start face gestures'), findsNothing);
    expect(find.textContaining('need a tablet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
