import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  testWidgets('holding a row offers New tab, which opens that score', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Score? opened;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ScoresPopover(
            current: sampleScores.first,
            top: 0,
            onDismiss: () {},
            onEditMetadata: (_) {},
            onNewTab: (s) => opened = s,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final target = sampleScores[1];
    await tester.longPress(find.text(target.title).first);
    // The wide menu's page is still loading: no settling.
    await tester.pump();
    expect(find.byTooltip('New tab'), findsOneWidget);
    expect(find.text('Select multiple'), findsOneWidget);
    expect(find.text('Open on page 1'), findsOneWidget);

    await tester.tap(find.byTooltip('New tab'));
    await tester.pump();
    expect(opened?.id, target.id);
  });
}
