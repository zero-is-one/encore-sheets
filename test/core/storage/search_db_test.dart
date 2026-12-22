import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart';
import 'package:encore_sheets/core/storage/db/search_db.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LibraryDb db;
  late LibraryStore store;

  setUp(() async {
    db = LibraryDb.memory();
    store = LibraryStore(db);
    final lib = Library.shared = Library.sample();
    lib
      ..add(
        const Score(
          id: 900,
          title: 'Humoresque',
          composer: 'Antonín Dvořák',
          tags: ['Encore'],
        ),
      )
      ..add(const Score(id: 901, title: 'Ave Maria', composer: 'Schubert'));
    store.schedule(lib);
    await store.flush();
  });

  tearDown(() => db.close());

  test('scores match anywhere in a word, case and accents ignored', () async {
    expect(await db.searchScores('DVORAK'), [900]);
    expect(await db.searchScores('moresq'), [900]);
    expect(await db.searchScores('encore'), contains(900));
    expect(
      await db.searchScores('encore', columns: {SearchColumn.title}),
      isNot(contains(900)),
    );
  });

  test('short queries match too, titles first', () async {
    final ids = await db.searchScores('av');
    expect(ids.first, 901);
  });

  test('an edit is indexed with the save, a deletion dropped', () async {
    final lib = Library.shared;
    lib.update(lib.byId(901).copyWith(title: 'Ständchen'));
    store.schedule(lib);
    await store.flush();
    expect(await db.searchScores('standchen'), [901]);
    expect(await db.searchScores('maria'), isEmpty);
    lib
      ..trashScores([901])
      ..emptyTrash();
    store.schedule(lib);
    await store.flush();
    expect(await db.searchScores('standchen'), isEmpty);
  });

  test('page text: hits with the words around them', () async {
    await db.putPageText(900, 'v1', [
      'Allegro moderato',
      '',
      'Lacrimosa dies illa, qua resurget ex favilla',
    ]);
    final hits = await db.searchPages('lacrimosa');
    expect(hits, hasLength(1));
    expect(hits.single.scoreId, 900);
    expect(hits.single.page, 2);
    expect(hits.single.snippet, contains('${hitStart}Lacr'));
    expect(await db.pageTextState(), {900: 'v1'});
    await db.dropPageText(900);
    expect(await db.searchPages('lacrimosa'), isEmpty);
  });

  test('page text: other scores leave room for those asked for', () async {
    await db.putPageText(900, 'v1', ['Lacrimosa', 'Lacrimosa', 'Lacrimosa']);
    await db.putPageText(901, 'v1', ['Lacrimosa and many other words here']);
    final hits = await db.searchPages('lacrimosa', limit: 2, among: [901]);
    expect([for (final h in hits) h.scoreId], [901]);
    expect(await db.searchPages('lacrimosa', among: const []), isEmpty);
  });

  test("page text: a score's pages are replaced and dropped by row id "
      'range, the others kept', () async {
    await db.putPageText(900, 'v1', ['Lacrimosa one', 'Lacrimosa two']);
    await db.putPageText(901, 'v1', ['Lacrimosa three']);
    await db.putPageText(900, 'v2', ['Dies irae']);
    expect(
      [for (final h in await db.searchPages('lacrimosa')) h.scoreId],
      [901],
    );
    expect((await db.searchPages('dies irae')).single.scoreId, 900);
    await db.dropPageText(901);
    expect(await db.searchPages('lacrimosa'), isEmpty);
    expect(await db.searchPages('dies irae'), hasLength(1));
    expect(await db.pageTextState(), {900: 'v2'});
  });
}
