import 'dart:convert';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart';
import 'package:flutter_test/flutter_test.dart';

const _my = MusicLibrary.starterUid;

/// [l] as JSON text, to compare two libraries whole.
String _json(Library l) => jsonEncode(l.toJson());

void main() {
  late LibraryDb db;
  late LibraryStore store;
  late Library lib;

  setUp(() {
    db = LibraryDb.memory();
    store = LibraryStore(db);
    lib = Library.shared = Library.sample();
  });

  tearDown(() => db.close());

  /// Saves [lib], then checks a fresh read of the database gives it back.
  Future<void> savedAndBack() async {
    store.schedule(lib);
    await store.flush();
    final back = await LibraryStore(db).read();
    expect(back, isNotNull);
    expect(_json(back!), _json(lib));
  }

  test('nothing saved reads as null', () async {
    expect(await store.read(), isNull);
  });

  test('the sample library comes back as it was saved', () async {
    await savedAndBack();
  });

  test('edits save only what changed, and read back the same', () async {
    await savedAndBack();
    final s = lib.scores[3];
    lib.update(s.copyWith(title: 'Renamed', tags: ['Jazz', 'Duo']));
    await savedAndBack();
    lib.opened(lib.scores.last.id);
    await savedAndBack();
    lib.trashScores([lib.scores[1].id]);
    await savedAndBack();
    lib.recover(lib.trash.first.score.id);
    await savedAndBack();
    lib.add(Score(id: lib.nextScoreId, title: 'New chart'));
    await savedAndBack();
    lib.emptyTrash();
    await savedAndBack();
  });

  test('categories and their values read back, renames included', () async {
    final c = lib.addCategory(_my, 'Instrument')!;
    lib
      ..addCategoryValue(_my, c.uid, 'Piano')
      ..addCategoryValue(_my, c.uid, 'Violin');
    final s = lib.scores.first;
    lib.update(s.withCategory(c.uid, ['Violin', 'Piano']));
    await savedAndBack();
    lib.renameCategoryValue(_my, c.uid, 'Violin', 'Violino');
    await savedAndBack();
    lib.moveCategoryValue(_my, c.uid, 1, 0);
    await savedAndBack();
    lib.deleteCategory(_my, c.uid);
    await savedAndBack();
    // Nothing uses its values any more: they're gone.
    final left = await db.select(db.categoryValues).get();
    expect(left.where((v) => v.categoryUid == c.uid), isEmpty);
  });

  test('setlists and libraries read back', () async {
    final l = lib.setlists.first;
    lib.addToSetlist(l.id, [lib.scores.last.id]);
    await savedAndBack();
    lib.deleteSetlist(lib.setlists.last.id);
    await savedAndBack();
    lib.addLibrary('Band');
    await savedAndBack();
  });

  test('opening a score rewrites one sort key', () async {
    await savedAndBack();
    final before = {
      for (final r in await db.select(db.scores).get()) r.id: r.sortKey,
    };
    final id = lib.scores.last.id;
    lib.opened(id);
    await savedAndBack();
    final after = {
      for (final r in await db.select(db.scores).get()) r.id: r.sortKey,
    };
    final moved = [
      for (final e in after.entries)
        if (before[e.key] != e.value) e.key,
    ];
    expect(moved, [id]);
  });

  test('a failed save is written whole with the next one', () async {
    await savedAndBack();
    await db.customStatement('DROP TABLE tombstones');
    lib.update(lib.scores.first.copyWith(title: 'Lost?'));
    store.schedule(lib);
    await store.flush();
    await db.customStatement(
      'CREATE TABLE tombstones (kind TEXT NOT NULL, uid TEXT NOT NULL, '
      'at TEXT NOT NULL, PRIMARY KEY (kind, uid))',
    );
    await savedAndBack();
  });
}
