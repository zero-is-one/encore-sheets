import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/features/library/categories/categories_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _my = MusicLibrary.starterUid;

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const LocalizedApp(
      home: Scaffold(body: CategoriesPanel(libraryUid: _my)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('a new category is picked, and values are added to it', (
    tester,
  ) async {
    await _pump(tester, const Size(1100, 800));
    expect(find.textContaining('No categories yet'), findsOneWidget);

    await tester.tap(find.text('New category'));
    await tester.pumpAndSettle();
    final c = Library.shared.categoriesOf(_my).single;
    expect(c.name, 'New category');

    await tester.enterText(find.byType(TextField).first, 'Instrument');
    await tester.enterText(find.byType(TextField).last, 'Violin');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final now = Library.shared.categoriesOf(_my).single;
    expect(now.name, 'Instrument');
    expect(now.values, ['Violin']);
    expect(find.text('Instrument'), findsWidgets);
    expect(find.text('no scores'), findsOneWidget);

    await tester.tap(find.text('One value'));
    await tester.pumpAndSettle();
    expect(Library.shared.categoriesOf(_my).single.single, isTrue);
  });

  testWidgets('narrow, a picked category shows in place of the list', (
    tester,
  ) async {
    final lib = Library.shared;
    lib
      ..addCategory(_my, 'Instrument')
      ..addCategory(_my, 'Age group');
    await _pump(tester, const Size(420, 800));
    expect(find.text('Color'.toUpperCase()), findsNothing);

    await tester.tap(find.text('Age group'));
    await tester.pumpAndSettle();
    expect(find.text('COLOR'), findsOneWidget);
    expect(find.text('Instrument'), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Instrument'), findsOneWidget);
  });

  testWidgets('deleting a category asks first', (tester) async {
    Library.shared.addCategory(_my, 'Instrument');
    await _pump(tester, const Size(1100, 800));
    await tester.tap(find.text('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('Delete “Instrument”?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(Library.shared.categoriesOf(_my), isEmpty);
  });
}
