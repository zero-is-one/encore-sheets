import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/ui/lane_row.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  for (final switched in [false, true]) {
    testWidgets('the name of a lane ${switched ? 'switches it' : 'opens it'}, '
        'what crosses opens it', (tester) async {
      final opened = <SyncSide>[];
      var toggled = 0;
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: LaneRow(
              lane: Lane.annotations,
              on: !switched,
              toHere: const [],
              toThere: const [(uid: 'a', title: 'Minuet')],
              onToggle: switched ? () => toggled++ : null,
              onOpen: opened.add,
            ),
          ),
        ),
      );
      expect(find.text('Minuet'), findsOneWidget);
      await tester.tap(find.byIcon(TablerIcons.arrow_right));
      expect(opened, [SyncSide.there]);
      await tester.tap(find.text('Annotations'));
      expect(toggled, switched ? 1 : 0);
      expect(opened, hasLength(switched ? 1 : 2));
    });
  }

  test('only annotations, audio and deletions can be left out', () {
    List<Lane> switches(SyncMode mode) => [
      for (final lane in Lane.values)
        if (laneToggled(lane, const SyncOptions(), mode) case final o?)
          if (!laneOn(lane, o)) lane,
    ];
    const three = [Lane.annotations, Lane.audio, Lane.trash];
    expect(switches(SyncMode.device), three);
    expect(switches(SyncMode.cloud), three);
    expect(switches(SyncMode.backup), [Lane.annotations, Lane.audio]);
  });
}
