import 'dart:async';

import 'package:encore_sheets/core/storage/edit_hold.dart';
import 'package:encore_sheets/core/widgets/edit_hold_frame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final events = <String>[];

  Future<void> pump(WidgetTester tester) async {
    events.clear();
    await tester.pumpWidget(
      LocalizedApp(
        home: EditHoldFrame(
          child: Focus(
            autofocus: true,
            onKeyEvent: (_, e) {
              if (e is KeyDownEvent) events.add(e.logicalKey.keyLabel);
              return KeyEventResult.handled;
            },
            child: Listener(
              key: const ValueKey('page'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => events.add('down'),
              onPointerUp: (_) => events.add('up'),
              onPointerCancel: (_) => events.add('cancel'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  final page = find.byKey(const ValueKey('page'));

  testWidgets('no touches or editing keys while held, pages still turn', (
    tester,
  ) async {
    await pump(tester);
    final written = Completer<void>();
    unawaited(EditHold.run(() => written.future));
    await tester.pump();
    await tester.tap(page, warnIfMissed: false);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    expect(events, ['Page Down']);
    expect(find.textContaining('Sync is making'), findsNothing);
    await tester.pump(EditHoldFrame.cardAfter);
    expect(find.textContaining('Sync is making'), findsOneWidget);
    written.complete();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Sync is making'), findsNothing);
    await tester.tap(page);
    expect(events, ['Page Down', 'down', 'up']);
  });

  testWidgets('a stroke under way is finished first, or ended', (tester) async {
    await pump(tester);
    for (final lifted in [true, false]) {
      events.clear();
      final stroke = await tester.startGesture(tester.getCenter(page));
      unawaited(EditHold.run(() async => events.add('written')));
      await tester.pump();
      expect(events, ['down']);
      if (lifted) {
        await stroke.up();
      } else {
        await tester.pump(EditHoldFrame.finishWithin);
      }
      await tester.pump();
      expect(events, ['down', lifted ? 'up' : 'cancel', 'written']);
    }
  });

  test('what waits for the end goes on after it', () async {
    final written = Completer<void>();
    final work = EditHold.run(() => written.future);
    var over = false;
    final wait = EditHold.over.then((_) => over = true);
    await Future<void>.delayed(Duration.zero);
    expect(over, isFalse);
    written.complete();
    await Future.wait([work, wait]);
    await EditHold.over;
  });
}
