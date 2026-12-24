import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/ui/lane_row.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  for (final asks in [0, 1]) {
    testWidgets('a lane switched off still opens on '
        '${asks > 0 ? 'a question' : 'what crosses'}', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: LaneRow(
              lane: Lane.details,
              on: false,
              switchable: true,
              toHere: [if (asks == 0) (uid: 'a', title: 'Minuet')],
              toThere: const [],
              asks: asks,
              onToggle: () {},
              onOpen: (_) => opened++,
            ),
          ),
        ),
      );
      if (asks == 0) expect(find.text('Minuet'), findsOneWidget);
      await tester.tap(find.byIcon(TablerIcons.arrow_left));
      expect(opened, 1);
    });
  }

  test('asking about deleted scores, the Trash lane is on, for good', () {
    for (final rule in [MergeRule.ask, MergeRule.onlyNewAsk]) {
      final o = SyncOptions(rule: rule, delete: false);
      expect(laneOn(Lane.trash, o), isTrue);
      expect(laneSwitchable(Lane.trash, o), isFalse);
    }
    expect(
      laneOn(Lane.trash, const SyncOptions(rule: MergeRule.onlyNew)),
      isFalse,
    );
  });

  test('the Audio lane switched off and on is as it was', () {
    const o = SyncOptions(audio: AudioMode.noTransfer);
    final off = laneToggled(Lane.audio, o);
    expect(off.audio, AudioMode.ignore);
    // The app was closed in between, and another option changed.
    final later = SyncOptions.fromJson(off.toJson()).copyWith(midi: false);
    expect(laneToggled(Lane.audio, later).audio, AudioMode.noTransfer);
    expect(
      laneToggled(
        Lane.audio,
        SyncOptions.fromJson(const {'audio': 'ignore'}),
      ).audio,
      AudioMode.transfer,
    );
  });
}
