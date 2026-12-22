import 'package:encore_sheets/features/reader/reader_shortcuts.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final b = InputBindings.shared;
  late List<ReaderAction> ran;

  /// Key presses and repeats the reader left to the app.
  late List<KeyEvent> passed;

  setUp(() {
    b.restoreDefaults();
    ran = [];
    passed = [];
  });
  tearDown(b.restoreDefaults);

  /// The reader's keys around [child]. [typing] can change while it's up.
  Future<void> pump(
    WidgetTester tester, {
    required Widget child,
    ValueNotifier<bool>? typing,
    ValueChanged<ReaderAction>? onAction,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Focus(
        onKeyEvent: (_, e) {
          if (e is! KeyUpEvent) passed.add(e);
          return KeyEventResult.ignored;
        },
        child: ValueListenableBuilder(
          valueListenable: typing ?? ValueNotifier(false),
          builder: (context, typing, child) => ReaderKeys(
            bindings: readerShortcuts(
              onAction: (a) {
                ran.add(a);
                onAction?.call(a);
              },
              onEscape: () {},
              typing: typing,
            ),
            child: child!,
          ),
          child: Material(child: child),
        ),
      ),
    ),
  );

  Future<void> hold(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    int repeats = 5,
  }) async {
    await tester.sendKeyDownEvent(key);
    await tester.pump();
    for (var i = 0; i < repeats; i++) {
      await tester.sendKeyRepeatEvent(key);
      await tester.pump();
    }
    await tester.sendKeyUpEvent(key);
    await tester.pump();
  }

  testWidgets('a held pedal turns one page; the next press turns again', (
    tester,
  ) async {
    await pump(tester, child: const Focus(autofocus: true, child: SizedBox()));
    await hold(tester, LogicalKeyboardKey.pageDown);
    expect(ran, [ReaderAction.next]);
    await hold(tester, LogicalKeyboardKey.pageDown);
    expect(ran, [ReaderAction.next, ReaderAction.next]);
    expect(passed, isEmpty);
  });

  testWidgets('a held key switches a toggle once', (tester) async {
    b.bind(ReaderAction.audio, LogicalKeyboardKey.f8);
    await pump(tester, child: const Focus(autofocus: true, child: SizedBox()));
    await hold(tester, LogicalKeyboardKey.f8);
    expect(ran, [ReaderAction.audio]);
  });

  testWidgets("holding an arrow doesn't move the focus", (tester) async {
    final first = FocusNode();
    addTearDown(first.dispose);
    await pump(
      tester,
      child: Column(
        children: [
          TextButton(
            focusNode: first,
            autofocus: true,
            onPressed: () {},
            child: const Text('1'),
          ),
          TextButton(onPressed: () {}, child: const Text('2')),
        ],
      ),
    );
    await tester.pump();
    await hold(tester, LogicalKeyboardKey.arrowDown);
    expect(ran, [ReaderAction.next]);
    expect(first.hasPrimaryFocus, isTrue);
  });

  testWidgets('held arrows still move the caret while typing', (tester) async {
    final field = TextEditingController(text: 'prelude')
      ..selection = const TextSelection.collapsed(offset: 0);
    addTearDown(field.dispose);
    await pump(
      tester,
      typing: ValueNotifier(true),
      child: TextField(controller: field, autofocus: true),
    );
    await tester.pump();
    field.selection = const TextSelection.collapsed(offset: 0);
    await hold(tester, LogicalKeyboardKey.arrowRight, repeats: 2);
    expect(field.selection.baseOffset, 3);
    expect(ran, isEmpty);
  });

  testWidgets("a key held as its action opens a field doesn't type in it", (
    tester,
  ) async {
    b.bind(ReaderAction.openFind, LogicalKeyboardKey.keyT);
    final typing = ValueNotifier(false);
    await pump(
      tester,
      typing: typing,
      onAction: (_) => typing.value = true,
      child: const Focus(autofocus: true, child: SizedBox()),
    );
    await hold(tester, LogicalKeyboardKey.keyT);
    expect(ran, [ReaderAction.openFind]);
    expect(passed, isEmpty);
    // Pressed anew, it belongs to the field.
    await hold(tester, LogicalKeyboardKey.keyT, repeats: 1);
    expect(ran, hasLength(1));
    expect(passed, hasLength(2));
  });

  testWidgets('Enter turns the page', (tester) async {
    await pump(tester, child: const Focus(autofocus: true, child: SizedBox()));
    await hold(tester, LogicalKeyboardKey.enter);
    expect(ran, [ReaderAction.next]);
  });

  testWidgets('Enter presses a focused button instead', (tester) async {
    var pressed = 0;
    await pump(
      tester,
      child: TextButton(
        autofocus: true,
        onPressed: () => pressed++,
        child: const Text('Play'),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(pressed, 1);
    expect(ran, isEmpty);
  });

  testWidgets('Enter stays with a focused text field', (tester) async {
    await pump(tester, child: const TextField(autofocus: true));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(ran, isEmpty);
    expect(passed, hasLength(1));
  });

  testWidgets('a field the reader has not been told of still gets its keys', (
    tester,
  ) async {
    final field = TextEditingController(text: 'prelude')
      ..selection = const TextSelection.collapsed(offset: 7);
    addTearDown(field.dispose);
    await pump(tester, child: TextField(controller: field, autofocus: true));
    await tester.pump();
    await hold(tester, LogicalKeyboardKey.arrowLeft, repeats: 1);
    await hold(tester, LogicalKeyboardKey.space, repeats: 0);
    expect(ran, isEmpty);
    expect(field.selection.baseOffset, 5);
    // Pedals still turn.
    await hold(tester, LogicalKeyboardKey.pageDown);
    expect(ran, [ReaderAction.next]);
  });
}
