import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/score_details/details_header.dart';
import 'package:encore_sheets/features/reader/score_details/details_key_field.dart';
import 'package:encore_sheets/features/reader/score_details/details_property_parts.dart';
import 'package:encore_sheets/features/reader/score_details/score_details_card.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../../helpers/phone_sizes.dart';

void main() {
  setUp(() => Library.shared = Library.sample());
  tearDown(() => Library.shared = Library.sample());

  Future<Score> pump(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    VoidCallback? onNewTab,
  }) async {
    final score = Library.shared.scores.first;
    await tester.pumpWidget(
      LocalizedApp(
        locale: locale,
        home: Scaffold(
          body: ScoreDetailsCard(
            score: score,
            page: 2,
            pageCount: score.pages,
            onClose: () {},
            onNewTab: onNewTab ?? () {},
            onPreview: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return score;
  }

  for (final c in phoneCases) {
    testWidgets('rows, whole marks and every pane on $c', (tester) async {
      setScreen(tester, c.size, scale: c.scale);
      await pump(tester, locale: c.locale);
      expect(tester.takeException(), isNull);
      expect(find.byType(DetailsTile), findsNothing);
      final rows = find.byType(DetailsRow);
      expect(rows, findsNWidgets(4));
      for (final row in rows.evaluate().indexed) {
        final box = tester.getRect(rows.at(row.$1));
        final value = find.descendant(
          of: rows.at(row.$1),
          matching: find.byType(DetailsScale),
        );
        if (value.evaluate().isEmpty) continue;
        final marks = tester.getRect(value);
        expect(marks.width, inInclusiveRange(145, 155));
        expect(marks.right, lessThanOrEqualTo(box.right));
      }
      final tabs = find.descendant(
        of: find.byType(DetailsTabs),
        matching: find.byType(InkWell),
      );
      expect(tabs, findsNWidgets(4));
      for (var i = 3; i >= 0; i--) {
        await tester.ensureVisible(tabs.at(i));
        await tester.tap(tabs.at(i));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.ensureVisible(find.byType(DetailsKeyField));
      await tester.tap(find.byType(DetailsKeyField));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('all four tabs fit, and New tab is an icon', (tester) async {
    setScreen(tester, const Size(320, 640));
    var opened = 0;
    await pump(tester, onNewTab: () => opened++);
    final row = tester.getRect(find.byType(DetailsTabs));
    expect(tester.getRect(find.text('File')).right, lessThan(row.right));
    expect(find.text('New tab'), findsNothing);
    await tester.tap(find.byTooltip('New tab'));
    expect(opened, 1);
  });

  testWidgets('a long title takes two lines and keeps its pencil', (
    tester,
  ) async {
    setScreen(tester, const Size(360, 740));
    final score = await pump(tester);
    Library.shared.update(
      score.copyWith(title: 'Prelude, Fugue and Allegro in E flat major'),
    );
    await tester.pumpAndSettle();
    final title = find.textContaining('Prelude, Fugue');
    expect(tester.getSize(title).height, greaterThan(44));
    expect(find.byIcon(TablerIcons.pencil), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rating and duration are set from their rows', (tester) async {
    setScreen(tester, const Size(360, 740));
    final score = await pump(tester);
    final scale = tester.getRect(find.byType(DetailsScale).first);
    await tester.tapAt(scale.centerRight - const Offset(12, 0));
    await tester.pumpAndSettle();
    expect(Library.shared.tryById(score.id)!.rating, 5);
    final field = find.descendant(
      of: find.byType(DetailsRow),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, '4:05');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(Library.shared.tryById(score.id)!.seconds, 245);
  });
}
