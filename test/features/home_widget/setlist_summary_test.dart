import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/home_widget/setlist_summary.dart';
import 'package:encore_sheets/features/links/encore_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

void main() {
  late Library lib;

  setUp(() => lib = Library.shared = Library.sample());
  tearDown(() => Library.shared = Library.sample());

  Map<String, Object?> summary() => setlistSummary(lib, _l10n);
  List<Map<String, Object?>> pieces() =>
      (summary()['pieces']! as List).cast<Map<String, Object?>>();
  LinkTarget follow(Object? link) =>
      resolveLink(EncoreLink.parse(Uri.parse(link! as String))!, lib);

  /// A saved setlist of [ids], left at [position].
  Setlist opened(List<int> ids, {int position = 1}) {
    final l = lib.saveSetlist(
      Setlist(id: 'new', name: 'Wedding', meta: '', scoreIds: ids),
    );
    lib.play(l.id, position);
    return l;
  }

  test('lists the first pieces and how many more there are', () {
    final ids = [for (final s in lib.scores.take(5)) s.id];
    opened([...ids, ...ids, ...ids]);
    final s = summary();
    expect(s['title'], 'Wedding');
    expect(s['message'], isNull);
    expect(pieces(), hasLength(widgetPieces));
    expect(pieces().first['title'], lib.byId(ids.first).title);
    final more = s['more']! as List;
    expect(more, hasLength(widgetPieces + 1));
    expect(more[3], '12 more');
    expect(more[widgetPieces], '3 more');
  });

  test('shows a length only once it is set', () {
    opened([1, 2]);
    lib
      ..update(lib.byId(1).copyWith(seconds: 185))
      ..update(lib.byId(2).copyWith(clearSeconds: true));
    expect([for (final p in pieces()) p['length']], ['3:05', '']);
  });

  test('says nothing more once every piece shows', () {
    opened([1, 2]);
    expect(summary()['more'], ['2 more', '1 more', '']);
  });

  test('a piece opens there, also when the score is in it twice', () {
    final l = opened([1, 2, 1]);
    final t = follow(pieces()[2]['link']);
    expect(t.setlist!.id, l.id);
    expect((t.score!.id, t.slot), (1, 2));
    expect(follow(pieces()[0]['link']).slot, 0);
  });

  test('the title opens where it was left, after other scores too', () {
    final l = opened([1, 2, 3], position: 2);
    lib.closeSetlist();
    final t = follow(summary()['open']);
    expect((t.setlist!.id, t.score!.id, t.slot), (l.id, 2, 1));
    // Opening it in the app still starts at the first piece.
    expect(lib.setlistById(l.id)!.resumeEntry!.slot, 0);
  });

  test('where it was left follows the piece when reordered', () {
    final l = opened([1, 2, 3], position: 2);
    lib
      ..closeSetlist()
      ..saveSetlist(l.copyWith(scoreIds: [2, 3, 1]));
    final t = follow(summary()['open']);
    expect((t.score!.id, t.slot), (2, 0));
    expect(pieces().first['title'], lib.byId(2).title);
  });

  test('a rename shows', () {
    final l = opened([1]);
    lib.saveSetlist(l.copyWith(name: 'Wedding, 24 April'));
    expect(summary()['title'], 'Wedding, 24 April');
  });

  test('an empty slot keeps its place and opens the setlist', () {
    final l = opened([1, 2]);
    lib.saveSetlist(l.copyWith(placeholders: [(index: 1, note: 'Hymn TBC')]));
    expect(
      [for (final p in pieces()) p['title']],
      [lib.byId(1).title, 'Hymn TBC', lib.byId(2).title],
    );
    expect(pieces()[1]['length'], isNull);
    expect(pieces()[1]['link'], summary()['open']);
    expect(follow(pieces()[2]['link']).slot, 1);
  });

  test('no setlist, or a deleted one, offers the list', () {
    final l = opened([1]);
    final deleted = lib.deleteSetlists([l.id]);
    final s = summary();
    expect(s['title'], 'Today’s setlist');
    expect(s['message'], _l10n.widgetSetlistNone);
    expect(s['pieces'], isEmpty);
    expect(
      EncoreLink.parse(Uri.parse(s['open']! as String)),
      isA<SetlistsLink>(),
    );
    // Undo brings it back.
    lib.restoreSetlists(deleted);
    expect(summary()['title'], 'Wedding');
  });

  test('a setlist with no pieces says so', () {
    opened([]);
    expect(summary()['title'], 'Wedding');
    expect(summary()['message'], _l10n.widgetSetlistEmpty);
    expect(summary()['open'], 'encore://setlists');
  });

  test('what was opened last is saved', () {
    opened([1, 2, 3], position: 3);
    lib.closeSetlist();
    final back = Library.fromJson(lib.toJson());
    expect(back.lastSetlist!.name, 'Wedding');
    expect(back.lastPosition, 3);
  });
}
