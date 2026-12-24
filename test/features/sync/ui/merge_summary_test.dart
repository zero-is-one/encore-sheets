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

  group('setlists, libraries and blank papers show what differs', () {
    final at = DateTime.utc(2026);
    List<MergeRow> rows(
      GroupKind kind,
      Map<String, Object?> here,
      Map<String, Object?>? there,
    ) {
      SideGroup group(Map<String, Object?> data) => SideGroup(
        uid: 'g',
        name: 'Recital',
        at: at,
        data: {'name': 'Recital', ...data},
      );
      return mergeRows(
        _en,
        MergeQuestion(
          kind: there == null ? QuestionKind.groupOnlyOne : QuestionKind.group,
          title: 'Recital',
          groupKind: kind,
          here: group(here),
          there: there == null ? null : group(there),
        ),
      ).skip(1).toList();
    }

    MergeRow different(String label) =>
        (label: label, here: 'Different', there: 'Different');

    test('a setlist\'s notes and folder, not its scores', () {
      List<Object?> entries(String title) => [
        {'u': 's1', 't': title},
      ];
      expect(
        rows(
          GroupKind.setlist,
          {'entries': entries('Aria'), 'notes': 'Encore', 'folder': ''},
          {'entries': entries('Aria 2'), 'notes': '', 'folder': 'May'},
        ),
        [
          (label: 'Folder', here: 'None', there: 'May'),
          (label: 'Notes', here: 'Encore', there: 'None'),
        ],
      );
    });

    test('a library\'s categories', () {
      Map<String, Object?> categories(String name, String value) => {
        'categories': [
          {
            'uid': 'c',
            'name': name,
            'values': [value],
          },
        ],
      };
      expect(rows(GroupKind.library, categories('Level', 'Easy'), {}), [
        (label: 'Categories', here: 'Level', there: 'None'),
      ]);
      expect(
        rows(
          GroupKind.library,
          categories('Level', 'Easy'),
          categories('Level', 'Hard'),
        ),
        [different('Categories')],
      );
    });

    test('a blank paper\'s pages', () {
      expect(rows(GroupKind.paper, {'pages': 1}, {'pages': 2}), [
        (label: 'Pages', here: '1 page', there: '2 pages'),
      ]);
    });

    test('what has no name here', () {
      expect(rows(GroupKind.setlist, {'perform': true}, {'perform': false}), [
        different('Other settings'),
      ]);
    });

    test('one only a side has', () {
      final only = rows(GroupKind.setlist, {
        'entries': [
          {'u': 's1', 't': 'Aria'},
        ],
      }, null);
      expect(only, [
        (label: 'Name', here: 'Recital', there: 'None'),
        (label: 'Scores', here: '1 score: Aria', there: 'None'),
      ]);
    });
  });
}
