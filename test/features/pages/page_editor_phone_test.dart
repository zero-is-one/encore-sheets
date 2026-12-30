import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/pages/page_editor_screen.dart';
import 'package:encore_sheets/features/pages/widgets/insert_pages_menu.dart';
import 'package:encore_sheets/features/pages/widgets/page_editor_header.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/phone_fit.dart';

void main() {
  Finder inHeader(Finder f) =>
      find.descendant(of: find.byType(PageEditorHeader), matching: f);

  Future<void> pump(
    WidgetTester tester,
    Size size, {
    double scale = 1,
    Locale locale = const Locale('en'),
  }) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      LocalizedApp(
        locale: locale,
        home: PageEditorScreen(
          score: sampleScores.first,
          pageCount: 4,
          thumbBuilder: (context, page) =>
              Center(child: Text('$page', key: ValueKey('pdf-$page'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('upright, the title is over the buttons', (tester) async {
    for (final size in uprightPhones) {
      await pump(tester, size);
      final title = find.text('Rearrange pages');
      expect(isCut(tester, title), isFalse);
      for (final button in [
        inHeader(find.text('Insert pages')),
        find.byTooltip('Undo'),
        find.text('Done'),
      ]) {
        expect(
          tester.getRect(button).top,
          greaterThan(tester.getRect(title).bottom),
        );
      }
      expect(isCut(tester, inHeader(find.text('Insert pages'))), isFalse);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a tablet and a phone sideways keep one row', (tester) async {
    for (final size in const [Size(800, 1280), ...sidewaysPhones]) {
      await pump(tester, size);
      expect(tester.getSize(find.byType(PageEditorHeader)).height, 72);
      expect(
        tester.getCenter(find.text('Done')).dy,
        moreOrLessEquals(
          tester.getCenter(find.byTooltip('Back')).dy,
          epsilon: 1,
        ),
      );
    }
  });

  for (final size in [...uprightPhones, ...sidewaysPhones]) {
    testWidgets('fits and works with large text, in German: $size', (
      tester,
    ) async {
      await pump(tester, size, scale: 1.3, locale: const Locale('de'));
      expect(tester.takeException(), isNull);
      // The insert menu stays on the screen, its list of scores too.
      await tester.tap(inHeader(find.text('Seiten einfügen')));
      await tester.pumpAndSettle();
      final menu = find.byType(InsertPagesMenu);
      await tester.tap(
        find.descendant(of: menu, matching: find.byType(InkWell)).first,
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(menu).bottom, lessThanOrEqualTo(size.height));
      expect(
        tester.getRect(menu).top,
        lessThan(tester.getRect(find.byType(PageEditorHeader)).bottom),
      );
      await tester.tapAt(Offset(5, size.height - 5));
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      await tester.tap(find.byKey(const ValueKey('pdf-1')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
