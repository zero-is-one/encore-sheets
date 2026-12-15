import 'package:encore_sheets/features/reader/marks/note_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _short = 'Breathe here.\nThen follow the cello.';
final _long = List.filled(200, 'Count the rests with the horns.').join('\n');

/// The card for a button at [at], on a screen of [size]. Returns how often
/// it was closed and its pencil tapped.
Future<({int Function() closed, int Function() edited})> _open(
  WidgetTester tester, {
  required Size size,
  required Rect? at,
  String text = _short,
  bool canEdit = true,
  ValueGetter<Rect?>? locate,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  var closed = 0;
  var edited = 0;
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: NoteCardLayer(
          title: 'Bar 12',
          text: text,
          at: at,
          locate: locate ?? () => at,
          onClose: () => closed++,
          onEdit: canEdit ? () => edited++ : null,
        ),
      ),
    ),
  );
  return (closed: () => closed, edited: () => edited);
}

Rect _card(WidgetTester tester) => tester.getRect(
  find.ancestor(of: find.text('Bar 12'), matching: find.byType(Container)).last,
);

void main() {
  const screens = {
    'portrait tablet': Size(820, 1180),
    'landscape tablet': Size(1180, 820),
    'small window': Size(420, 360),
  };
  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('stays on screen by every edge: $name', (tester) async {
      final screen = Offset.zero & size;
      for (final text in [_short, _long]) {
        for (final x in [0.02, 0.5, 0.98]) {
          for (final y in [0.02, 0.5, 0.98]) {
            final at = Rect.fromCenter(
              center: Offset(size.width * x, size.height * y),
              width: 80,
              height: 28,
            );
            await tester.pumpWidget(const SizedBox());
            await _open(tester, size: size, at: at, text: text);
            final card = _card(tester);
            expect(tester.takeException(), isNull);
            expect(screen.expandToInclude(card), screen, reason: '$at');
            // Beside the button, not on it, where there's room.
            if (size.height > 600) {
              expect(card.overlaps(at), isFalse, reason: '$at');
            }
          }
        }
      }
    });
  }

  testWidgets('a long note scrolls', (tester) async {
    await _open(
      tester,
      size: const Size(820, 1180),
      at: const Rect.fromLTWH(300, 200, 80, 28),
      text: _long,
    );
    final view = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(view.position.maxScrollExtent, greaterThan(0));
    await tester.drag(find.byType(Scrollable), const Offset(0, -150));
    expect(view.position.pixels, greaterThan(0));
  });

  testWidgets('a press outside closes it, one inside does not', (tester) async {
    final card = await _open(
      tester,
      size: const Size(820, 1180),
      at: const Rect.fromLTWH(300, 200, 80, 28),
    );
    await tester.tap(find.text(_short));
    expect(card.closed(), 0);
    await tester.tapAt(const Offset(40, 1000));
    expect(card.closed(), 1);
  });

  testWidgets('the pencil edits; without editing there is none', (
    tester,
  ) async {
    const at = Rect.fromLTWH(300, 200, 80, 28);
    final card = await _open(tester, size: const Size(820, 1180), at: at);
    await tester.tap(find.byTooltip('Edit note'));
    expect((card.edited(), card.closed()), (1, 0));
    await tester.pumpWidget(const SizedBox());
    await _open(tester, size: const Size(820, 1180), at: at, canEdit: false);
    expect(find.byTooltip('Edit note'), findsNothing);
  });

  testWidgets('follows its button when the screen turns', (tester) async {
    var at = const Rect.fromLTWH(600, 200, 80, 28);
    await _open(tester, size: const Size(820, 1180), at: at, locate: () => at);
    at = const Rect.fromLTWH(900, 300, 80, 28);
    tester.view.physicalSize = const Size(1180, 820);
    await tester.pumpAndSettle();
    expect(_card(tester).top, at.bottom + 10);
  });
}
