import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/gesture_guide.dart';
import 'package:encore_sheets/features/reader/widgets/gesture_illustration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Widget _host(ReaderPrefs prefs, VoidCallback onClose) => LocalizedApp(
  home: Scaffold(
    body: GestureGuide(prefs: prefs, onClose: onClose),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester, Widget app) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
  }

  testWidgets('shows a drawing for each gesture and closes on Got it', (
    tester,
  ) async {
    var closed = false;
    await pump(tester, _host(ReaderPrefs(), () => closed = true));

    expect(find.byType(GestureIllustration), findsNWidgets(5));
    expect(find.text('Tap the edges'), findsOneWidget);
    expect(find.text('Touch and hold'), findsOneWidget);
    expect(find.text('Open the display options.'), findsOneWidget);
    expect(find.text('Tap with two fingers'), findsOneWidget);
    expect(find.text('Mark up. Undo while marking up.'), findsOneWidget);
    expect(
      find.text('Start / stop metronome. Redo while marking up.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Got it'));
    expect(closed, isTrue);
  });

  testWidgets('leaves out gestures that are turned off', (tester) async {
    final prefs = ReaderPrefs()
      ..tapZones = false
      ..holdForDisplay = false
      ..twoFingerTap = FingerTapAction.nothing;
    await pump(tester, _host(prefs, () {}));

    expect(find.byType(GestureIllustration), findsNWidgets(3));
    expect(find.text('Tap the edges'), findsNothing);
    expect(find.text('Touch and hold'), findsNothing);
    // Still undoes while marking up.
    expect(find.text('Undo while marking up.'), findsOneWidget);
  });
}
