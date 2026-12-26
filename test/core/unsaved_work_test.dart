import 'dart:async';

import 'package:encore_sheets/core/storage/save_trouble.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/core/widgets/close_unsaved.dart';
import 'package:encore_sheets/core/widgets/values/values_field.dart';
import 'package:encore_sheets/features/reader/score_details/saved_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/localized_app.dart';

void main() {
  tearDown(() {
    UnsavedWork.savers.clear();
    UnsavedWork.closers.clear();
    UnsavedWork.onNotSaved = null;
    UnsavedWork.unfinished.value = const [];
    SaveTrouble.shared.reset();
  });

  test('waits only for what has to be waited for', () async {
    var saved = 0;
    UnsavedWork.savers.add(() {
      saved++;
      return null;
    });
    expect(UnsavedWork.save(), isNull);
    expect(saved, 1);

    UnsavedWork.savers.add(() async => true);
    expect(await UnsavedWork.save(), isTrue);
    UnsavedWork.savers.add(() async => false);
    expect(await UnsavedWork.save(), isFalse);
    expect(saved, 3);
  });

  for (final (what, does) in [
    ('closing the app', UnsavedWork.closing),
    ('a link', () async => await UnsavedWork.save() ?? true),
  ]) {
    testWidgets('$what saves what is being typed first', (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      final heard = <Object>[];
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: Column(
              children: [
                SavedField(initial: 'Bach', onSave: heard.add),
                ValuesField(
                  label: 'Tags',
                  counts: const {},
                  vocab: const {},
                  touch: false,
                  onChanged: (v) => heard.add(v.keys.single),
                ),
              ],
            ),
          ),
        ),
      );
      UnsavedWork.savers.add(() {
        heard.add('savers');
        return null;
      });
      await tester.enterText(find.byType(TextField), 'J. S. Bach');
      expect(await does(), isTrue);
      expect(heard, ['J. S. Bach', 'savers']);

      heard.clear();
      await tester.tap(find.text('Add').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Recital');
      expect(await does(), isTrue);
      expect(heard, ['Recital', 'savers']);
    });
  }

  testWidgets('closing the app asks about what is half done, the rest saved, '
      'and closes once it may go', (tester) async {
    var closed = 0;
    const channel = MethodChannel('encore/app_exit');
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'close') closed++;
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    var saved = 0, asked = 0;
    UnsavedWork.savers.add(() {
      saved++;
      return null;
    });
    var answer = Completer<bool>();
    late final Unfinished drawing;
    drawing = Unfinished(() async {
      asked++;
      final go = await answer.future;
      if (go) UnsavedWork.setUnfinished(drawing, on: false);
      return go;
    });
    UnsavedWork.setUnfinished(drawing, on: true);
    expect(await UnsavedWork.closing(), isFalse);
    // The close button again: the same question.
    expect(await UnsavedWork.closing(), isFalse);
    expect((saved, asked, closed), (2, 1, 0));
    answer.complete(false);
    await tester.pumpAndSettle();
    expect(closed, 0);

    answer = Completer();
    expect(await UnsavedWork.closing(), isFalse);
    expect(asked, 2);
    answer.complete(true);
    await tester.pumpAndSettle();
    expect(closed, 1);
    expect(UnsavedWork.save(), isNull);
  });

  group('closing the app', () {
    test('goes ahead once all is saved', () async {
      UnsavedWork.savers.add(() async => true);
      UnsavedWork.onNotSaved = () => fail('nothing to ask');
      expect(await UnsavedWork.closing(), isTrue);
    });

    test('waits when a screen could not save', () async {
      UnsavedWork.savers.add(() async => false);
      var asked = 0;
      UnsavedWork.onNotSaved = () {
        asked++;
        return true;
      };
      expect(await UnsavedWork.closing(), isFalse);
      expect(asked, 1);
      UnsavedWork.savers
        ..clear()
        ..add(() => throw StateError('no'));
      expect(await UnsavedWork.closing(), isFalse);
    });

    test('waits when a document could not be saved', () async {
      SaveTrouble.shared.failed('it', 'test', 'full', null, () async {});
      UnsavedWork.onNotSaved = () => true;
      expect(await UnsavedWork.closing(), isFalse);
    });

    test('goes ahead with nowhere to ask', () async {
      UnsavedWork.savers.add(() async => false);
      expect(await UnsavedWork.closing(), isTrue);
      UnsavedWork.onNotSaved = () => false;
      expect(await UnsavedWork.closing(), isTrue);
    });

    test('a save that hangs is waited for a while only', () async {
      final wait = UnsavedWork.wait;
      UnsavedWork.wait = const Duration(milliseconds: 20);
      addTearDown(() => UnsavedWork.wait = wait);
      UnsavedWork.savers.add(() => Completer<bool>().future);
      UnsavedWork.onNotSaved = () => true;
      expect(await UnsavedWork.closing(), isFalse);
    });
  });

  group('the question', () {
    late GlobalKey<NavigatorState> navigator;
    late int closed;

    Future<void> ask(WidgetTester tester) async {
      closed = 0;
      const channel = MethodChannel('encore/app_exit');
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'close') closed++;
          return null;
        });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      navigator = GlobalKey();
      await tester.pumpWidget(
        LocalizedApp(navigatorKey: navigator, home: const Text('The page')),
      );
      expect(askCloseUnsaved(navigator.currentState!.overlay), isTrue);
      // Closing again doesn't ask twice.
      expect(askCloseUnsaved(navigator.currentState!.overlay), isTrue);
      await tester.pump();
      expect(find.text('Close anyway'), findsOneWidget);
    }

    testWidgets('Try again closes once saved', (tester) async {
      var works = false;
      UnsavedWork.savers.add(() async => works);
      await ask(tester);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(closed, 0);
      expect(find.text('Close anyway'), findsOneWidget);
      works = true;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(closed, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Close anyway closes, even while a save hangs', (tester) async {
      UnsavedWork.savers.add(() => Completer<bool>().future);
      await ask(tester);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.tap(find.text('Close anyway'));
      await tester.pump();
      expect(closed, 1);
      await tester.pump(UnsavedWork.wait);
      await tester.pumpWidget(const SizedBox());
    });

    for (final (how, stay) in [
      ('Escape', (WidgetTester t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
      ('a tap beside it', (WidgetTester t) => t.tapAt(const Offset(5, 5))),
    ]) {
      testWidgets('$how stays, also when a save under way then works', (
        tester,
      ) async {
        final saving = Completer<bool>();
        UnsavedWork.savers.add(() => saving.future);
        await ask(tester);
        UnsavedWork.onNotSaved = () => fail('asks again');
        await tester.tap(find.text('Try again'));
        await tester.pump();
        // The window's close button, pressed again meanwhile.
        final closing = UnsavedWork.closing();
        await stay(tester);
        saving.complete(true);
        await tester.pumpAndSettle();
        expect(closed, 0);
        expect(await closing, isFalse);
        expect(find.text('Close anyway'), findsNothing);
        // The next close is a new one.
        expect(await UnsavedWork.closing(), isTrue);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('the close button pressed again asks nothing more after '
        'staying, and closes once saved without it', (tester) async {
      var saving = Completer<bool>();
      UnsavedWork.savers.add(() => saving.future);
      await ask(tester);
      var asked = 0;
      UnsavedWork.onNotSaved = () {
        asked++;
        return true;
      };
      var closing = UnsavedWork.closing();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      saving.complete(false);
      await tester.pumpAndSettle();
      expect(await closing, isFalse);
      expect(asked, 0);

      saving = Completer();
      askCloseUnsaved(navigator.currentState!.overlay);
      await tester.pump();
      closing = UnsavedWork.closing();
      saving.complete(true);
      expect(await closing, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Escape stays in the app', (tester) async {
      await ask(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Close anyway'), findsNothing);
      expect(closed, 0);
      // And it can ask again.
      expect(askCloseUnsaved(navigator.currentState!.overlay), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
