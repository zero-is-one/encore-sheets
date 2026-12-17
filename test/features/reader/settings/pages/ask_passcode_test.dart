import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/settings/pages/ask_passcode.dart';
import 'package:encore_sheets/features/reader/settings/pages/restrictions_page.dart';
import 'package:encore_sheets/features/reader/settings/restrictions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  final r = Restrictions.shared;
  bool? answer;

  setUp(() {
    answer = null;
    r
      ..passcode = '1234'
      ..locked.add(Restriction.importShare);
  });
  tearDown(
    () => r
      ..passcode = null
      ..locked.clear()
      ..wrongTries = 0
      ..waitUntil = null
      ..now = DateTime.now,
  );

  Future<void> app(WidgetTester tester, {Size size = const Size(800, 900)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  answer = await askPasscode(context, LockedTool.share),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> ask(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> tapCode(WidgetTester tester, String code) async {
    for (final d in code.split('')) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
    for (final k in keys) {
      await tester.sendKeyEvent(k);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('the right code opens the tool; Cancel does not', (tester) async {
    await app(tester);
    await ask(tester);
    expect(find.text('Passcode to open Share'), findsOneWidget);
    await tapCode(tester, '9999');
    expect(find.text('Wrong passcode'), findsOneWidget);
    await tapCode(tester, '1234');
    expect(answer, isTrue);
    expect(find.text('Passcode to open Share'), findsNothing);

    await ask(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(answer, isFalse);
  });

  testWidgets('nothing is asked when it is not locked', (tester) async {
    r.locked.clear();
    await app(tester);
    await ask(tester);
    expect(answer, isTrue);
  });

  testWidgets('a hardware keyboard types it, Escape cancels', (tester) async {
    await app(tester);
    await ask(tester);
    await type(tester, const [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit9,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.numpad3,
      LogicalKeyboardKey.numpad4,
    ]);
    expect(answer, isTrue);
    await ask(tester);
    await type(tester, const [LogicalKeyboardKey.escape]);
    expect(answer, isFalse);
  });

  testWidgets('closing the keypad does not skip the wait, nor do Settings', (
    tester,
  ) async {
    var now = DateTime(2026);
    r.now = () => now;
    await app(tester);
    await ask(tester);
    for (var i = 0; i < Restrictions.freeTries; i++) {
      await tapCode(tester, '0000');
    }
    const wait = 'Too many wrong tries. Try again in 0:30.';
    expect(find.text(wait), findsOneWidget);
    await tapCode(tester, '1234');
    expect(answer, isNull);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    answer = null;
    await ask(tester);
    expect(find.text(wait), findsOneWidget);
    await type(tester, const [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ]);
    expect(answer, isNull);

    // It counts down, then takes the code.
    now = now.add(const Duration(seconds: 12));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('0:18'), findsOneWidget);
    now = now.add(const Duration(seconds: 18));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Too many'), findsNothing);
    await tapCode(tester, '1234');
    expect(answer, isTrue);

    for (var i = 0; i < Restrictions.freeTries; i++) {
      r.tryCode('0000');
    }
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: RestrictionsPage())),
      ),
    );
    await tester.pump();
    expect(find.text(wait), findsOneWidget);
    await tapCode(tester, '1234');
    expect(find.text('Set passcode'), findsNothing);
    expect(find.text('Enter the passcode to change restrictions'), findsOne);
  });

  testWidgets('it fits a small window', (tester) async {
    await app(tester, size: const Size(260, 300));
    await ask(tester);
    expect(tester.takeException(), isNull);
    final one = tester.getRect(find.text('1'));
    final three = tester.getRect(find.text('3'));
    expect(one.top, three.top);
    expect(three.right, lessThan(260));
    await tester.ensureVisible(find.text('0'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a score window only says so', (tester) async {
    WindowMode.scoreWindow = true;
    addTearDown(() => WindowMode.scoreWindow = false);
    await app(tester);
    await ask(tester);
    expect(answer, isFalse);
    expect(find.text('Share is locked by Restrictions'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
