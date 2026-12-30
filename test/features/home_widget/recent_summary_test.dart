import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/home_widget/recent_summary.dart';
import 'package:encore_sheets/features/links/encore_link.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

void main() {
  late Library lib;
  late List<String> opened;

  setUp(() {
    lib = Library.shared = Library.sample();
    lib.closeSetlist();
    opened = [];
    ReaderMemory.lastPage = {};
  });
  tearDown(() {
    Library.shared = Library.sample();
    ReaderMemory.lastPage = {};
  });

  Map<String, Object?> summary() =>
      recentSummary(lib, _l10n, setlistIds: opened);
  List<Map<String, Object?>> rows(String key) =>
      (summary()[key]! as List).cast<Map<String, Object?>>();
  LinkTarget follow(Object? link) =>
      resolveLink(EncoreLink.parse(Uri.parse(link! as String))!, lib);

  Setlist saved(String name, List<int> ids) =>
      lib.saveSetlist(Setlist(id: 'new', name: name, meta: '', scoreIds: ids));

  test('lists the scores opened last first, each opening itself', () {
    final last = lib.scores.last;
    lib.opened(last.id);
    final first = rows('scores').first;
    expect(first['title'], last.title);
    final t = follow(first['link']);
    expect((t.score!.id, t.setlist), (last.id, null));
    expect(rows('scores').length, lessThanOrEqualTo(widgetRows));
  });

  test('leaves out scores never opened', () {
    final never = {
      for (final s in lib.scores)
        if (s.openedAt == null) s.title,
    };
    expect(
      [for (final r in rows('scores')) r['title']].where(never.contains),
      isEmpty,
    );
  });

  test('says the page a score was left on, with a bar for a long one', () {
    final long = lib.scores.firstWhere((s) => s.pages > 3);
    lib.opened(long.id);
    expect(rows('scores').first['short'], long.composer);
    expect(rows('scores').first['progress'], isNull);
    ReaderMemory.lastPage[long.id] = 1;
    final row = rows('scores').first;
    expect(row['short'], 'Page 2 of ${long.pages}');
    expect(row['sub'], '${long.composer} · Page 2 of ${long.pages}');
    expect(row['progress'], (200 / long.pages).round());
  });

  test('the setlist opened last opens where it was left', () {
    final old = saved('Old', [1, 2, 3]);
    final wedding = saved('Wedding', [1, 2, 3]);
    lib
      ..play(wedding.id, 2)
      ..closeSetlist();
    opened = [wedding.id, old.id, 'deleted'];
    final lists = rows('setlists');
    expect([for (final r in lists) r['title']], ['Wedding', 'Old']);
    expect(lists.first['sub'], '3 scores');
    final t = follow(lists[0]['link']);
    expect((t.setlist!.id, t.score!.id, t.slot), (wedding.id, 2, 1));
    expect(follow(lists[1]['link']).slot, 0);
  });

  test('where it was left follows the piece when reordered', () {
    final l = saved('Wedding', [1, 2, 3]);
    lib
      ..play(l.id, 2)
      ..closeSetlist()
      ..saveSetlist(l.copyWith(scoreIds: [2, 3, 1]));
    final t = follow(rows('setlists').first['link']);
    expect((t.score!.id, t.slot), (2, 0));
  });

  test('a setlist with no pieces opens the list', () {
    opened = [saved('Empty', []).id];
    final row = rows('setlists').firstWhere((r) => r['title'] == 'Empty');
    expect(row['link'], 'encore://setlists');
  });

  test('a deleted setlist goes', () {
    final l = saved('Wedding', [1]);
    lib.play(l.id, 1);
    expect(rows('setlists').first['title'], 'Wedding');
    lib.deleteSetlists([l.id]);
    expect([for (final r in rows('setlists')) r['title']], isEmpty);
  });

  test('says what it is for while there is nothing to show', () {
    expect(summary()['message'], isNull);
    lib = Library.shared = Library.fromJson(const {});
    expect(summary()['message'], _l10n.widgetRecentNone);
  });
}
