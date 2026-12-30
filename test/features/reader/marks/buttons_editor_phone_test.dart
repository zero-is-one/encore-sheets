import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_editor.dart';
import 'package:encore_sheets/features/reader/marks/buttons_editor_layer.dart';
import 'package:encore_sheets/features/reader/marks/editor_bar.dart';
import 'package:encore_sheets/features/reader/marks/link_navigation.dart';
import 'package:encore_sheets/features/reader/marks/mark_card.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../../helpers/phone_fit.dart';

void main() {
  Future<ActionButtonsEditor> pump(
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
    final e = ActionButtonsEditor(ScoreMarks.empty(1));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      LocalizedApp(
        locale: locale,
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: ListenableBuilder(
            listenable: e,
            builder: (context, _) => ButtonsEditorLayer(
              editor: e,
              page: 0,
              run: LinkRun(),
              onGoTo: (_) {},
              onDone: () {},
              onPick: (c) => e.placeAtSpot(c, context.l10n),
              onChange: (c) => e.changeTo(c, context.l10n),
              onApplySize: (_, _) {},
            ),
          ),
        ),
      ),
    );
    return e;
  }

  testWidgets('upright, what to do is over the buttons, whole', (tester) async {
    for (final size in uprightPhones) {
      await pump(tester, size);
      final hint = find.textContaining('Tap the music');
      expect(isCut(tester, hint), isFalse);
      for (final button in [
        find.text('All 0'),
        find.byTooltip('Undo'),
        find.text('Done'),
      ]) {
        expect(
          tester.getRect(button).top,
          greaterThan(tester.getRect(hint).bottom),
        );
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a tablet and a phone sideways keep one row', (tester) async {
    for (final size in const [Size(800, 1280), ...sidewaysPhones]) {
      await pump(tester, size);
      final hint = find.textContaining('Tap the music');
      expect(isCut(tester, hint), isFalse);
      expect(
        tester.getCenter(find.text('Done')).dy,
        moreOrLessEquals(tester.getCenter(hint).dy, epsilon: 1),
      );
    }
  });

  for (final size in [...uprightPhones, ...sidewaysPhones]) {
    testWidgets('fits and works with large text, in German: $size', (
      tester,
    ) async {
      final e = await pump(
        tester,
        size,
        scale: 1.3,
        locale: const Locale('de'),
      );
      expect(isCut(tester, find.textContaining('Tippe')), isFalse);
      for (final d in [EditorDrawer.list, EditorDrawer.pedal]) {
        e.toggleDrawer(d);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$d');
        expect(
          tester.getRect(find.byType(EditorBar)).bottom,
          lessThanOrEqualTo(size.height),
        );
      }
      e.tapSpot(0, const Offset(0.5, 0.5));
      await tester.pump();
      expect(tester.takeException(), isNull);
      e.close();
      final b = e.placeButton(
        ButtonAction.tempo,
        0,
        const Offset(0.5, 0.5),
        label: '',
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // While typing, the card is over the keyboard with room to see it.
      final keyboard = size.height > 400 ? 280.0 : 190.0;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      final card = find
          .ancestor(
            of: find.byType(MarkCard),
            matching: find.byType(FrostedPanel),
          )
          .first;
      expect(e.selectedButton, b);
      expect(tester.getRect(card).height, greaterThanOrEqualTo(90));
      expect(
        tester.getRect(card).bottom,
        lessThanOrEqualTo(size.height - keyboard),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
