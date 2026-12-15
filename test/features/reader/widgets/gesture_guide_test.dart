import 'package:encore_sheets/features/reader/reader_gestures.dart';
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

    expect(find.byType(GestureIllustration), findsNWidgets(4));
    expect(find.text('Tap the edges'), findsOneWidget);
    expect(find.text('Touch and hold'), findsOneWidget);
    expect(find.text('Open the display options.'), findsOneWidget);
    expect(find.text('Tap with two fingers'), findsOneWidget);
    expect(find.text('Tap with three fingers'), findsNothing);
    expect(find.text('Mark up. Tap again to stop.'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    expect(closed, isTrue);
  });

  testWidgets('leaves out gestures that are turned off', (tester) async {
    final prefs = ReaderPrefs()..tapZones = false;
    prefs.gestures.clear();
    await pump(tester, _host(prefs, () {}));

    expect(find.byType(GestureIllustration), findsNWidgets(2));
    expect(find.text('Tap the edges'), findsNothing);
    expect(find.text('Touch and hold'), findsNothing);
    // Still stops marking up.
    expect(find.text('Tap again to stop.'), findsOneWidget);
  });

  testWidgets('a two-finger tap that no longer finishes does not say so', (
    tester,
  ) async {
    final prefs = ReaderPrefs();
    prefs.markupGestures[ReaderGesture.twoFingerTap] = MarkupAction.undo;
    await pump(tester, _host(prefs, () {}));

    expect(find.text('Mark up'), findsOneWidget);
    expect(find.textContaining('Tap again to stop'), findsNothing);
  });
}
