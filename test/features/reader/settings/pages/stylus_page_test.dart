import 'dart:async';

import 'package:encore_sheets/features/reader/annotation/stylus/pencil_gestures.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/stylus_page.dart';
import 'package:encore_sheets/features/reader/settings/prefs_json.dart';
import 'package:encore_sheets/features/reader/settings/stylus_actions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  final prefs = StylusPrefs.shared;
  final pencil = PencilGestures.shared;
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() {
    stylusFromJson(prefs, stylusToJson(StylusPrefs()));
    pencil
      ..supported = const {}
      ..preferred = const {};
  });

  /// Shows the page on an iPad whose native side answers [state].
  Future<void> pump(WidgetTester tester, Map<String, String>? state) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      PencilGestures.channel,
      (call) async => call.method == 'state' ? state : null,
    );
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: StylusPage())),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String row, String action) async {
    await tester.tap(find.text(row));
    await tester.pumpAndSettle();
    await tester.tap(find.text(action).last);
    await tester.pumpAndSettle();
  }

  final iPad = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('only the gestures the iPad senses have a row', (tester) async {
    await pump(tester, {'doubleTap': 'eraser'});
    expect(find.text('Double-tap'), findsOneWidget);
    expect(find.text('Squeeze'), findsNothing);
  }, variant: iPad);

  testWidgets('elsewhere there is only the side button', (tester) async {
    await pump(tester, {'doubleTap': 'eraser', 'squeeze': 'palette'});
    expect(find.text('Double-tap'), findsNothing);
    expect(find.text('Squeeze'), findsNothing);
    await pick(tester, 'Side button', 'Undo');
    expect(prefs.button, StylusAction.undo);
    await pick(tester, 'Side button', 'Nothing');
    expect(prefs.button, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the return delay is picked from a menu', (tester) async {
    prefs.returnOnLift = true;
    await pump(tester, null);
    await pick(tester, 'After', '1 s');
    expect(prefs.returnDelay, 1);
    expect(find.text('1 s'), findsOneWidget);
  });

  testWidgets('each row says what it does and sets it', (tester) async {
    await pump(tester, {'doubleTap': 'eraser', 'squeeze': 'ignore'});
    expect(find.text('iPad setting: Pen / eraser'), findsOneWidget);
    expect(find.text('iPad setting: Nothing'), findsOneWidget);
    await pick(tester, 'Squeeze', 'Show pens');
    expect(prefs.pencil[PencilGesture.squeeze], StylusAction.showPens);
    expect(find.text('Show pens'), findsOneWidget);
    await pick(tester, 'Double-tap', 'Nothing');
    expect(prefs.pencil, isNot(contains(PencilGesture.doubleTap)));
    expect(tester.takeException(), isNull);
  }, variant: iPad);

  testWidgets('a gesture from the native side is passed on', (tester) async {
    await pump(tester, {'doubleTap': 'eraser'});
    await pencil.init();
    final made = <PencilGesture>[];
    final sub = pencil.made.listen(made.add);
    unawaited(
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        PencilGestures.channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('gesture', {
            'gesture': 'doubleTap',
            'preferred': 'previous',
          }),
        ),
        (_) {},
      ),
    );
    await tester.pump();
    expect(made, [PencilGesture.doubleTap]);
    expect(pencil.preferred[PencilGesture.doubleTap], 'previous');
    unawaited(sub.cancel());
    PencilGestures.channel.setMethodCallHandler(null);
  }, variant: iPad);
}
