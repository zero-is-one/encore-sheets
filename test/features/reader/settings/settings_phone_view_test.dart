import 'package:encore_sheets/features/reader/settings/app_settings_card.dart';
import 'package:encore_sheets/features/reader/settings/pages/language_page.dart';
import 'package:encore_sheets/features/reader/settings/pages/page_turners_page.dart';
import 'package:encore_sheets/features/reader/settings/setting_entries.dart';
import 'package:encore_sheets/features/reader/settings/settings_phone_view.dart';
import 'package:encore_sheets/features/reader/widgets/reader_dialogs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _upright = Size(320, 640);
const _sideways = Size(640, 320);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  var closed = 0;

  Future<void> pump(
    WidgetTester tester,
    Size size, {
    SettingEntry? open,
  }) async {
    closed = 0;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: AppSettingsCard(open: open, onClose: () => closed++),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// How many vertical scrollers [finder] is in that can move.
  int scrollers(WidgetTester tester, Finder finder) {
    var n = 0;
    tester.element(finder).visitAncestorElements((e) {
      if (e is StatefulElement && e.state is ScrollableState) {
        final s = e.state as ScrollableState;
        if (s.position.axis == Axis.vertical &&
            s.position.maxScrollExtent > 0) {
          n++;
        }
      }
      return true;
    });
    return n;
  }

  testWidgets('upright: one column under one header row', (tester) async {
    await pump(tester, _upright);
    expect(find.byType(ReaderDialog), findsNothing);
    expect(tester.getSize(find.byType(SettingsPhoneView)), _upright);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byTooltip('All settings'), findsNothing);
    await tester.tap(find.text('Display'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Display'), findsOneWidget);
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    expect(find.text('Theme'), findsOneWidget);
    await tester.tap(find.byTooltip('Display'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('All settings'));
    await tester.pumpAndSettle();
    expect(find.text('General'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    expect(closed, 1);
  });

  testWidgets('sideways: the categories stay on the left', (tester) async {
    await pump(tester, _sideways);
    expect(find.byType(ReaderDialog), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    // Nothing to go back to: the list is there.
    expect(find.byTooltip('All settings'), findsNothing);
    await tester.tap(find.text('Display'));
    await tester.pumpAndSettle();
    expect(find.text('General'), findsOneWidget);
    // Its name in the list, and over its rows.
    expect(find.text('Display'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Close'));
    expect(closed, 1);
  });

  for (final size in [_upright, _sideways]) {
    testWidgets('one thing scrolls at a time: $size', (tester) async {
      await pump(tester, size, open: SettingEntry.pageTurners);
      expect(find.byType(PageTurnersPage), findsOneWidget);
      expect(scrollers(tester, find.text('Ignore double presses').first), 1);
      await pump(tester, size);
      await tester.pumpWidget(const SizedBox());
      await pump(tester, size, open: SettingEntry.language);
      expect(find.byType(LanguagePage), findsOneWidget);
      expect(scrollers(tester, find.text('Deutsch')), 1);
    });

    testWidgets('every setting opens and fits: $size', (tester) async {
      for (final e in SettingEntry.values) {
        await tester.pumpWidget(const SizedBox());
        await pump(tester, size, open: e);
        expect(find.byType(SettingsPhoneView), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$e');
      }
    });
  }

  testWidgets('a page stays open, with its state, when the phone turns', (
    tester,
  ) async {
    await pump(tester, _upright, open: SettingEntry.language);
    final before = tester.state(find.byType(LanguagePage));
    tester.view.physicalSize = _sideways;
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(LanguagePage)), before);
  });

  testWidgets('the Bluetooth hint is under Keyboard pedals on a phone', (
    tester,
  ) async {
    Future<(Rect, Rect)> rects(Size size) async {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, size, open: SettingEntry.pageTurners);
      return (
        tester.getRect(find.textContaining('Keyboard pedals')),
        tester.getRect(find.text('Pair in system Bluetooth')),
      );
    }

    final (label, hint) = await rects(_upright);
    expect(hint.top, greaterThanOrEqualTo(label.bottom));
    final (wide, beside) = await rects(const Size(1200, 1600));
    expect(beside.left, greaterThanOrEqualTo(wide.right));
  });

  testWidgets('a tablet keeps the card', (tester) async {
    for (final size in const [Size(800, 1280), Size(1152, 720)]) {
      await pump(tester, size);
      expect(find.byType(ReaderDialog), findsOneWidget);
      expect(find.byType(SettingsPhoneView), findsNothing);
      expect(find.text('ENCORE SHEETS'), findsOneWidget);
    }
  });
}
