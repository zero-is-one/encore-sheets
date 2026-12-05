import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tab_bar.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/score_dropdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  testWidgets('tabs show their titles; tap selects, × closes, + adds', (
    tester,
  ) async {
    final tabs = ReaderTabs()
      ..showing(sampleScores[0])
      ..add(sampleScores[1]);
    final selected = <int>[];
    final closed = <int>[];
    var added = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ReaderTabBar(
            tabs: tabs,
            onSelect: selected.add,
            onClose: closed.add,
            onAdd: () => added++,
          ),
        ),
      ),
    );
    expect(find.text(sampleScores[0].title), findsOneWidget);
    expect(find.text(sampleScores[1].title), findsOneWidget);

    await tester.tap(find.text(sampleScores[0].title));
    expect(selected, [0]);
    await tester.tap(find.byTooltip('Close tab').last);
    expect(closed, [1]);
    await tester.tap(find.byTooltip('New tab'));
    expect(added, 1);

    // The bar follows the tabs on its own.
    tabs.add(sampleScores[2]);
    await tester.pump();
    expect(find.text(sampleScores[2].title), findsOneWidget);
  });

  testWidgets('a blank tab is named New tab', (tester) async {
    final tabs = ReaderTabs()
      ..showing(sampleScores[0])
      ..add(sampleScores[0], blank: true);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ReaderTabBar(
            tabs: tabs,
            onSelect: (_) {},
            onClose: (_) {},
            onAdd: () {},
          ),
        ),
      ),
    );
    expect(find.text('New tab'), findsOneWidget);
    expect(find.text(sampleScores[0].title), findsOneWidget);
  });

  testWidgets('the title dropdown offers New tab', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Center(
            child: ScoreDropdown(
              score: sampleScores.first,
              setlist: null,
              setlistSlot: -1,
              onPickPiece: (_) {},
              onEdit: () {},
              onNewTab: () => opened++,
              onDismiss: () {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('New tab'));
    expect(opened, 1);
  });
}
