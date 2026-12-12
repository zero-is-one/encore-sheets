import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/merge_asker.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/ui/merge_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  test('details show only the differing labeled fields, in words', () {
    final old = DateTime.utc(2026, 1, 1);
    final q = MergeQuestion(
      kind: QuestionKind.section,
      title: 'Clair de lune',
      section: ScoreSection.details,
      hereAt: old,
      thereAt: DateTime.utc(2026, 2, 1),
      here: SectionValue(
        at: old,
        data: {
          'title': 'Clair de lune',
          'tags': ['Piano', 'Recital', 'Impressionist'],
          'rating': 0,
          'addedAt': '2025-01-01',
        },
      ),
      there: SectionValue(
        at: old,
        data: {
          'title': 'Clair de lune',
          'tags': <String>[],
          'rating': 4,
          'addedAt': '2025-02-02',
        },
      ),
    );
    final rows = mergeRows(_en, q);
    expect(rows.map((r) => r.label), [
      _en.syncMergeRowChanged,
      _en.detailsFieldTags,
      _en.detailsFieldRating,
    ]);
    expect(rows[1].here, '3 tags: Piano, Recital, Impressionist');
    expect(rows[1].there, _en.commonNone);
    expect(rows[2].here, _en.commonNone);
    expect(rows[2].there, '4 stars');
    expect(olderSide(q), SyncSide.here);
  });
}
