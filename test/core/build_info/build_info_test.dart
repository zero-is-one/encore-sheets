import 'package:encore_sheets/core/build_info/build_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('reads the values tool/tablet.ps1 sends', () {
    final info = BuildInfo.fromValues(const {
      'slot': 'main',
      'branch': 'main',
      'commit': '3c9e8da',
      'dirty': 'true',
      'worktree': 'encore-sheets',
      'loadedAt': '2026-12-01T14:32:00.0000000+01:00',
      'kind': 'reload',
      'color': '#4FC3F7',
      'isolateId': 'isolates/1',
    });
    expect(info.known, isTrue);
    expect(info.dirty, isTrue);
    expect(info.commitLabel, '3c9e8da+changes');
    expect(info.color, const Color(0xFF4FC3F7));
    expect(info.loadedAt!.toUtc(), DateTime.utc(2026, 12, 1, 13, 32));
    expect(
      info.describe(),
      allOf(contains('Slot: main'), contains('Commit: 3c9e8da+changes')),
    );
  });

  test('is unknown without values, as in release builds', () {
    final info = BuildInfo.fromValues(const {'color': 'blue'});
    expect(info.known, isFalse);
    expect(info.color, isNull);
    expect(info.loadedAt, isNull);
    expect(info.describe(), isEmpty);
  });
}
