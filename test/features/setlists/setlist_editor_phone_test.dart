import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_screen.dart';
import 'package:encore_sheets/features/setlists/widgets/details_card.dart';
import 'package:encore_sheets/features/setlists/widgets/editor_bars.dart';
import 'package:encore_sheets/features/setlists/widgets/score_picker_pane.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/phone_fit.dart';

void main() {
  setUp(() => Library.shared = Library.sample());

  final grade3 = sampleSetlists.firstWhere((l) => l.id == 'grade3');
  final add = find.byKey(const ValueKey('add-scores'));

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
        home: SetlistEditorScreen(setlist: grade3),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('upright, the name is over the buttons', (tester) async {
    for (final size in uprightPhones) {
      await pump(tester, size);
      final name = find.text(grade3.name);
      expect(isCut(tester, name), isFalse);
      expect(
        tester.getCenter(name).dx,
        moreOrLessEquals(size.width / 2, epsilon: 1),
      );
      expect(isCut(tester, find.text('Add scores')), isFalse);
      for (final button in [
        add,
        find.byTooltip('Share'),
        find.byTooltip('Play the setlist'),
        find.byTooltip('Done'),
      ]) {
        final r = tester.getRect(button);
        expect(r.top, greaterThan(tester.getRect(name).bottom));
        expect(r.right, lessThanOrEqualTo(size.width - 12));
      }
      await tester.tap(name);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Spring');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Spring'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a tablet and a phone sideways keep one row', (tester) async {
    for (final size in const [Size(800, 1280), ...sidewaysPhones]) {
      await pump(tester, size);
      expect(
        tester.getSize(find.byType(EditorTopBar)).height,
        EditorTopBar.height,
      );
      expect(
        tester.getCenter(add).dy,
        tester.getCenter(find.byTooltip('Back')).dy,
      );
    }
  });

  for (final size in [...uprightPhones, ...sidewaysPhones]) {
    testWidgets('fits with large text, in German: $size', (tester) async {
      await pump(tester, size, scale: 1.3, locale: const Locale('de'));
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Its search has room over the keyboard.
      final keyboard = size.height > 400 ? 280.0 : 190.0;
      await tester.tap(
        find.descendant(
          of: find.byType(ScorePickerPane),
          matching: find.byIcon(TablerIcons.search),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.descendant(
        of: find.byType(ScorePickerPane),
        matching: find.byType(TextField),
      );
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(search).bottom,
        lessThanOrEqualTo(size.height - keyboard),
      );
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = FakeViewPadding.zero;
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(TablerIcons.folder).first);
      await tester.pumpAndSettle();
      final card = find.byType(DetailsCard);
      expect(tester.getRect(card).bottom, lessThanOrEqualTo(size.height));
      // The keyboard comes up under the last field.
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();
      final left = size.height - keyboard;
      expect(tester.getRect(card).bottom, lessThanOrEqualTo(left));
      expect(
        tester.getRect(find.byType(TextField).last).top,
        lessThan(left - 20),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
