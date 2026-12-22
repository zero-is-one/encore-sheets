import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_draft.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_maker.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_studio_pad.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => stampMaker.value = null);

  Future<StampDraft> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final d = StampDraft()..mode = MakerMode.draw;
    stampMaker.value = d;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: StampStudioLayer(session: AnnotationSession()),
        ),
      ),
    );
    await tester.pump();
    return d;
  }

  testWidgets('a stroke down the pad draws, the sheet staying put', (
    tester,
  ) async {
    final d = await pump(tester, const Size(860, 430));
    final before = tester.getTopLeft(find.byType(StudioPad));
    final g = await tester.startGesture(before + const Offset(120, 40));
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, 8));
      await tester.pump();
    }
    await g.up();
    expect(d.strokes.single.points.length, 9);
    expect(tester.getTopLeft(find.byType(StudioPad)), before);
  });

  testWidgets('the name being typed stays above the keyboard', (tester) async {
    await pump(tester, const Size(1180, 820));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 400);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(TextField)).bottom, lessThan(420));
  });
}
