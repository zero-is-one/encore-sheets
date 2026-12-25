import 'package:encore_sheets/core/values/recent_values.dart';
import 'package:encore_sheets/core/widgets/values/value_chips.dart';
import 'package:encore_sheets/core/widgets/values/values_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _vocab = {
  'Recital': 5,
  'Romantic': 3,
  'Rachmaninoff': 2,
  'Baroque': 2,
  'Folk': 1,
};

final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);
final _touch = TargetPlatformVariant.only(TargetPlatform.android);

/// The field's values after the last change.
late ValueCounts _got;

Future<void> _pump(
  WidgetTester tester, {
  ValueCounts counts = const {},
  int of = 1,
  List<ValueHint> hints = const [],
  bool splitCommas = false,
}) async {
  tester.view.physicalSize = const Size(1000, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _got = counts;
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: StatefulBuilder(
            builder: (context, setState) => ValuesField(
              label: 'Tags',
              counts: _got,
              of: of,
              vocab: _vocab,
              recentKey: 'test',
              hints: hints,
              splitCommas: splitCommas,
              onChanged: (c) => setState(() => _got = c),
            ),
          ),
        ),
      ),
    ),
  );
}

List<String> get _values => [
  for (final e in _got.entries)
    if (e.value > 0) e.key,
];

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => RecentValues.shared.fromJson(const {}));

  testWidgets('very many values: the first show, then more on asking', (
    tester,
  ) async {
    await _pump(
      tester,
      of: 200,
      counts: {for (var i = 0; i < 100; i++) 'Tag $i': 1},
    );
    expect(find.byType(ValueChip), findsNWidgets(30));
    await tester.tap(find.text('+70'));
    await tester.pump();
    expect(find.byType(ValueChip), findsNWidgets(60));
    await tester.tap(find.text('+40'));
    await tester.pump();
    expect(find.byType(ValueChip), findsNWidgets(100));
    expect(find.textContaining('+'), findsNothing);
  });

  group('desktop: a dropdown under the field', () {
    testWidgets('matches show their use; Enter takes the library spelling', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await _type(tester, 'rom');
      expect(find.text('Romantic'), findsOneWidget);
      expect(find.text('3 scores'), findsOneWidget);
      expect(find.text('Add “rom”'), findsOneWidget);
      await _type(tester, 'romantic');
      await _enter(tester);
      expect(_values, ['Romantic']);
      expect(RecentValues.shared.of('test'), ['Romantic']);
    }, variant: _desktop);

    testWidgets('empty: recent, then most used; arrows and Tab pick', (
      tester,
    ) async {
      RecentValues.shared.used('test', 'Folk');
      await _pump(tester);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('RECENT'), findsOneWidget);
      expect(find.text('MOST USED'), findsOneWidget);
      // Folk (recent), then Recital (most used).
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(_values, ['Recital']);
    }, variant: _desktop);

    testWidgets('a new value is added as typed, commas split several', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await _type(tester, 'Late night, Rec');
      await _enter(tester);
      expect(_values, ['Late night', 'Recital']);
    }, variant: _desktop);

    testWidgets('Backspace marks the last chip, then takes it out', (
      tester,
    ) async {
      await _pump(tester, counts: {'Folk': 1, 'Baroque': 1});
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(_values, ['Folk', 'Baroque']);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(_values, ['Folk']);
    }, variant: _desktop);

    testWidgets('Backspace held down leaves the values', (tester) async {
      await _pump(tester, counts: {'Folk': 1, 'Baroque': 1});
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(_values, ['Folk', 'Baroque']);
    }, variant: _desktop);

    testWidgets('Esc that closes the card keeps what is typed', (tester) async {
      _got = const {};
      var open = true;
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape): () =>
                      setState(() => open = false),
                },
                child: open
                    ? ValuesField(
                        label: 'Tags',
                        counts: _got,
                        vocab: _vocab,
                        onChanged: (c) => setState(() => _got = c),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await _type(tester, 'Late night');
      // The first hides the list, the next is the card's.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(open, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(open, isFalse);
      expect(_values, ['Late night']);
    }, variant: _desktop);

    testWidgets('Esc hides the list; hints are for touch only', (tester) async {
      await _pump(
        tester,
        hints: [(value: 'Folk', composer: null, shared: 0, of: 0)],
      );
      expect(find.text('Suggested'), findsNothing);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('MOST USED'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('MOST USED'), findsNothing);
    }, variant: _desktop);
  });

  group('touch: a picker sheet and suggestions', () {
    testWidgets('Add opens the sheet: rows tick, search adds a new value', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('ALL · 5'), findsOneWidget);
      await tester.tap(find.text('Baroque'));
      await tester.pumpAndSettle();
      expect(_values, ['Baroque']);

      await tester.enterText(find.byType(TextField), 'Late night');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add “Late night”'));
      await tester.pumpAndSettle();
      expect(_values, ['Baroque', 'Late night']);

      // Ticked again: taken out.
      await tester.tap(find.text('Baroque').last);
      await tester.pumpAndSettle();
      expect(_values, ['Late night']);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Search or add'), findsNothing);
    }, variant: _touch);

    testWidgets('commas split a new value only where they must', (
      tester,
    ) async {
      for (final split in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, counts: {'Folk': 1}, splitCommas: split);
        await tester.tap(find.text('Add'));
        await tester.pumpAndSettle();
        await _type(tester, 'Bach, folk, baroque,');
        await _enter(tester);
        expect(
          _values,
          split
              ? ['Folk', 'Bach', 'Baroque']
              : ['Folk', 'Bach, folk, baroque,'],
        );
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
      }
    }, variant: _touch);

    testWidgets('Enter keeps a value the score spells otherwise', (
      tester,
    ) async {
      await _pump(tester, counts: {'folk': 1});
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await _type(tester, 'folk');
      await _enter(tester);
      expect(_values, ['folk']);
    }, variant: _touch);

    testWidgets('a near spelling is offered first', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Rachmaninov');
      await tester.pumpAndSettle();
      expect(find.text('DID YOU MEAN'), findsOneWidget);
      await tester.tap(find.text('Rachmaninoff'));
      await tester.pumpAndSettle();
      expect(_values, ['Rachmaninoff']);
    }, variant: _touch);

    testWidgets('batch: a value some have is half ticked, then all, none, '
        'and back', (tester) async {
      await _pump(tester, counts: {'Recital': 3, 'Folk': 1}, of: 3);
      expect(find.text('1 of 3'), findsOneWidget);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      final folk = find.text('Folk').last;
      await tester.tap(folk);
      await tester.pumpAndSettle();
      expect(_got['Folk'], 3);
      await tester.tap(folk);
      await tester.pumpAndSettle();
      expect(_got.containsKey('Folk'), isFalse);
      await tester.tap(folk);
      await tester.pumpAndSettle();
      expect(_got['Folk'], 1);
    }, variant: _touch);

    testWidgets('suggestions sit under the field; a tap adds one', (
      tester,
    ) async {
      await _pump(
        tester,
        hints: [
          (value: 'Folk', composer: null, shared: 0, of: 0),
          (value: 'Romantic', composer: 'Chopin', shared: 9, of: 14),
        ],
      );
      expect(find.text('Suggested'), findsOneWidget);
      expect(find.text('in the name'), findsOneWidget);
      expect(find.text('9 of 14 by Chopin'), findsOneWidget);
      await tester.tap(find.text('Folk'));
      await tester.pumpAndSettle();
      expect(_values, ['Folk']);
      // Added ones go; with one left there's no Add all.
      expect(find.text('in the name'), findsNothing);
      expect(find.text('Add all'), findsNothing);
      await tester.tap(find.text('Romantic'));
      await tester.pumpAndSettle();
      expect(_values, ['Folk', 'Romantic']);
      expect(find.text('Suggested'), findsNothing);
    }, variant: _touch);

    testWidgets('Add all adds every suggestion', (tester) async {
      await _pump(
        tester,
        hints: [
          (value: 'Folk', composer: null, shared: 0, of: 0),
          (value: 'Baroque', composer: null, shared: 0, of: 0),
        ],
      );
      await tester.tap(find.text('Add all'));
      await tester.pumpAndSettle();
      expect(_values, ['Folk', 'Baroque']);
    }, variant: _touch);
  });
}
