import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/trash/trash.dart';
import 'package:encore_sheets/features/trash/trash_card.dart';
import 'package:encore_sheets/features/trash/widgets/trash_entry_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/phone_sizes.dart';

Future<void> _pump(WidgetTester tester, {Locale locale = const Locale('en')}) =>
    tester.pumpWidget(
      LocalizedApp(
        locale: locale,
        home: Scaffold(body: TrashCard(onClose: () {})),
      ),
    );

void main() {
  setUp(() => Library.shared = Library.sample());

  for (final c in phoneCases) {
    testWidgets('fits, with rows in view, on $c', (tester) async {
      setScreen(tester, c.size, scale: c.scale);
      await _pump(tester, locale: c.locale);
      expect(
        find
            .descendant(
              of: find.byType(TrashEntryRow),
              matching: find.byType(AppIcon),
            )
            .hitTestable(),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('More unfolds the explanation', (tester) async {
    setScreen(tester, const Size(360, 740));
    await _pump(tester);
    expect(find.textContaining('instead of being erased'), findsNothing);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.textContaining('instead of being erased'), findsOneWidget);
    expect(find.text('More'), findsNothing);
  });

  testWidgets('Delete is in the ⋯ menu, and still asks', (tester) async {
    setScreen(tester, const Size(360, 740));
    await _pump(tester);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Recover'), findsWidgets);
    final before = Trash.shared.items.length;
    await tester.tap(find.byTooltip('Options for Gnossienne No. 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.textContaining('for good'), findsWidgets);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(Trash.shared.items, hasLength(before - 1));
  });

  testWidgets('a tablet keeps both buttons and the whole explanation', (
    tester,
  ) async {
    setScreen(tester, const Size(800, 1280));
    await _pump(tester);
    expect(find.text('Delete'), findsWidgets);
    expect(find.text('More'), findsNothing);
    expect(find.textContaining('instead of being erased'), findsOneWidget);
  });
}
