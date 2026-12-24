import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/ui/lane_row.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
