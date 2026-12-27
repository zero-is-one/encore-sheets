import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist_folders.dart';
import 'package:encore_sheets/core/models/setlist_note.dart';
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

  test(
    'queued opens, stamps, metadata and playback keep snapshot order',
    () async {
      await savedAndBack();
      final snapshot = lib.scores;
      final first = snapshot.first;
      final last = snapshot.last;
      lib.opened(last.id);
      expect(lib.byId(last.id).openedAt, isNot(last.openedAt));
      expect(lib.scoreByUid(last.uid), same(lib.byId(last.id)));
      store.schedule(lib);
      final inFlight = store.flush();
      lib.opened(first.id);
      lib.opened(last.id);
      lib.update(lib.byId(first.id).copyWith(title: 'Edited'));
      lib.play(lib.setlists.first.id, 1);
      store.schedule(lib);
      await Future.wait([inFlight, store.flush()]);
      expect(snapshot.first, same(first));
      expect(snapshot.last, same(last));
      expect(lib.scores.first.id, last.id);
      expect(lib.scores[1].title, 'Edited');
      expect(_json((await LibraryStore(db).read())!), _json(lib));
      lib.trashScores([first.id]);
      await savedAndBack();
    },
  );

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

  test(
    'mixed additions, repeated trash moves and erasure survive a flush',
    () async {
      await savedAndBack();
      final a = lib.nextScoreId;
      lib.add(Score(id: a, title: 'New'));
      final b = lib.nextScoreId;
      lib.add(Score(id: b, title: 'Newer'));
      expect(b, a + 1);
      lib.opened(a);
      lib.trashScores([b, lib.scores.last.id]);
      lib.trashScores([a]);
      await savedAndBack();
      lib.emptyTrash();
      await savedAndBack();
      lib.add(Score(id: lib.nextScoreId, title: 'Reused id'));
      await savedAndBack();
    },
  );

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
    await db.customStatement(
      "CREATE TRIGGER fail_edit BEFORE UPDATE ON scores BEGIN SELECT RAISE(ABORT, 'test failure'); END",
    );
    lib.update(lib.scores.first.copyWith(title: 'Lost?'));
    store.schedule(lib);
    await store.flush();
    await db.customStatement('DROP TRIGGER fail_edit');
    expect((await LibraryStore(db).read())!.scores.first.title, isNot('Lost?'));
    await savedAndBack();
  });

  test('setlist folders and their order come back', () async {
    final l = lib.setlists.first;
    lib.addSetlistFolder('', 'Weddings');
    lib.moveSetlistTo(l.id, 'Weddings', order: [SetlistNode.setlistKey(l.uid)]);
    expect(lib.libraries.first.folders.places, isNotEmpty);
    await savedAndBack();
    lib.deleteSetlist(l.id);
    await savedAndBack();
  });

  test('setlists in the Trash come back whole, newest first', () async {
    await savedAndBack();
    final [a, b, c, ...] = lib.setlists;
    lib.saveSetlist(
      a.copyWith(
        scoreIds: [...a.scoreIds, a.scoreIds.first],
        placeholders: const [(index: 1, note: 'Hymn TBC')],
        notes: 'Bring the capo',
      ),
    );
    lib.deleteSetlist(a.id);
    await savedAndBack();
    lib.deleteSetlists([b.id, c.id]);
    await savedAndBack();
    expect(
      [for (final t in lib.trashedSetlists) t.setlist.id],
      [b.id, c.id, a.id],
    );
    lib.recoverSetlist(a.id);
    await savedAndBack();
    // An edit of one that was deleted brings it back.
    lib.saveSetlist(b.copyWith(name: 'Edited'));
    await savedAndBack();
    expect(lib.isSetlistTrashed(b.id), isFalse);
    // Erased ones are gone from the database too.
    lib.emptyTrash();
    await savedAndBack();
    expect(lib.erasedSetlists.keys, [c.uid]);
  });

  test('a copy from before setlist folders is brought up to date', () async {
    final dir = Directory.systemTemp.createTempSync('encore-old-db-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/library.db');
    final old = LibraryDb.open(file, background: false);
    final saved = LibraryStore(old)..schedule(lib);
    await saved.flush();
    await old.customStatement(
      'ALTER TABLE music_libraries DROP COLUMN folders',
    );
    await old.customStatement('ALTER TABLE setlists DROP COLUMN trashed_at');
    for (final column in ['notes_color', 'stickies']) {
      await old.customStatement('ALTER TABLE setlists DROP COLUMN $column');
    }
    await old.customStatement('PRAGMA user_version = 3');
    await old.close();

    final back = await Library.readFrom(file, copy: true);
    expect(back.scores.length, lib.scores.length);
    expect(back.libraries.single.folders.isEmpty, isTrue);
    expect(back.setlists.length, lib.setlists.length);
    expect(back.trashedSetlists, isEmpty);
    expect(back.setlists.every((l) => l.stickies.isEmpty), isTrue);
  });

  test("a setlist's notes come back", () async {
    final l = lib.setlists.first;
    lib.saveSetlist(
      l.copyWith(
        notes: 'Doors at 7',
        notesColor: () => 0xFF80C0FF,
        stickies: [
          SetlistNote(id: 5, text: 'Capo 2', place: l.placeAt(0)),
          const SetlistNote(id: 4, text: 'Black shirts', color: 0xFFFF80C0),
        ],
      ),
    );
    await savedAndBack();
    final back = (await LibraryStore(db).read())!.setlistById(l.id)!;
    expect(back.stickies, lib.setlistById(l.id)!.stickies);
    expect(back.notesColor, 0xFF80C0FF);
  });
}
