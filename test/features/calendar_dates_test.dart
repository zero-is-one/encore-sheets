import 'package:encore_sheets/features/ai/tools/practice_log_tools.dart';
import 'package:encore_sheets/features/ai/tools/tool_kit.dart';
import 'package:encore_sheets/features/trash/trash.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'practice edits reject invalid days instead of changing another day',
    () {
      for (final date in [
        '2026-11-31',
        '2026-02-29',
        '2026-00-01',
        '20261201',
        '2026-12-01T00:00',
      ]) {
        expect(
          () => PracticeLogTools.parseDay(date),
          throwsA(isA<ToolError>()),
        );
      }
      expect(PracticeLogTools.parseDay('2024-02-29'), DateTime(2024, 2, 29));
    },
  );

  test('Trash uses local midnight even for recent deletions', () {
    final now = DateTime(2026, 1, 1, 1);
    expect(
      Trash.daysSinceDeletion(DateTime(2025, 12, 31, 23).toUtc(), now: now),
      1,
    );
    expect(Trash.daysSinceDeletion(DateTime(2026), now: now), 0);
  });
}
