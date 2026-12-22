import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/models/relative_time.dart';
import 'package:encore_sheets/features/backup/backup_labels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(initializeDateFormatting);

  // The clocks go forward on 8 March 2026 in the US, 29 March in Europe.
  test('yesterday is yesterday across a clock change', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    for (final day in [8, 29]) {
      final then = DateTime(2026, 3, day, 18);
      final now = DateTime(2026, 3, day + 1, 10);
      expect(calendarDays(then, now), 1);
      expect(relativeTime(l10n, then, now: now), 'Yesterday');
      expect(backupTime(l10n, then, now: now), l10n.backupYesterday('18:00'));
    }
  });
}
