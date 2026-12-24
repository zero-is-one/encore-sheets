import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_source.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'msb_fixture.dart';

/// A song in a backup: its id, title, and the one bookmark in it.
typedef _Song = (int, String, String);

const _ann = (101, 'Ann', 'ann');
const _bob = (102, 'Bob', 'bob');
const _carol = (109, 'Carol', 'carol');
const _twin = (102, 'Ann', 'ann 2');

/// Backups of songs that are all made of the same two files, imported over
/// scores an earlier version made, which remembered only the last one.
void main() {
  late Directory dir;
  late Uint8List a;
  late Uint8List b;

  setUpAll(() async {
    await pdfrxInitialize();
    dir = await Directory.systemTemp.createTemp('msb_same_files_test');
    await AppStorage.init(dir: dir);
    a = await fixturePdf(1, label: 'Same A');
    b = await fixturePdf(1, label: 'Same B');
  });

  setUp(() {
    AppStorage.write('import-sources', {});
    Library.shared = Library.fromJson({});
  });

  tearDownAll(() async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Windows may hold the database open a moment longer.
    }
  });

  Future<OtherAppResult> import(List<_Song> songs) async {
    final f = MsbFixture(await dir.createTemp('fx'));
    for (final (i, (id, title, mark)) in songs.indexed) {
      f
        ..song(title, id: id)
        ..file(id, 'a.pdf', bytes: i == 0 ? a : null)
        ..file(id, 'b.pdf', bytes: i == 0 ? b : null)
        ..bookmark(id, mark, 0);
    }
    final backup = await openMobileSheetsBackup(
      f.write(),
      name: 'x',
      temp: dir,
    );
    final result = await backup.source!.run(
      const OtherAppChoices(
        parts: {OtherAppPart.scores, OtherAppPart.bookmarks},
      ),
      progress: (_) {},
      cancelled: () => false,
    );
    await backup.source!.dispose();
    return result;
  }

  /// Leaves what an earlier version remembered: the last score only.
  void forget() => AppStorage.write(
    'import-sources',
    AppStorage.read('import-sources')!..removeWhere(
      (k, _) => k.contains(' song ') || RegExp(r' pdf .').hasMatch(k),
    ),
  );

  /// The first imported called [title].
  Score titled(String title) =>
      (Library.shared.scores.toList()..sort((a, b) => a.id - b.id)).firstWhere(
        (s) => s.title == title,
      );

  /// Moves [title]'s import an hour back, so what is changed next is later.
  void age(String title) {
    final s = titled(title);
    final was = DateTime.now().subtract(const Duration(hours: 1));
    Library.shared
      ..update(s.copyWith(addedAt: was))
      ..stampSections(s.id, ScoreSection.values, was);
  }

  void rename(String title, String to) {
    age(title);
    Library.shared.update(titled(title).copyWith(title: to));
  }

  void trash(String title) => Library.shared.trashScores([titled(title).id]);

  void erase(String title) {
    final id = titled(title).id;
    Library.shared
      ..trashScores([id])
      ..eraseFromTrash(id);
  }

  void editPages(String title) {
    age(title);
    Library.shared.update(titled(title).copyWith(pages: 5));
  }

  void noSources() {
    for (final s in Library.shared.scores) {
      PdfSources.shared.remove(s.uid);
    }
  }

  void nothing() {}

  /// Another score of as many pages, which came [from] somewhere.
  void another(PdfSource? from, {String title = 'Another'}) {
    final lib = Library.shared;
    final id = lib.nextScoreId;
    lib.add(Score(id: id, title: title, pages: 2, addedAt: DateTime.now()));
    if (from != null) PdfSources.shared.added(lib.byId(id).uid, from);
  }

  final cases = <(String, List<_Song>, void Function(), List<_Song>, int)>[
    // Certain: the one score there is of these files.
    ('the only one', [_ann], nothing, [_ann], 1),
    ('renamed in MobileSheets', [_ann], nothing, [(101, 'New', 'ann')], 1),
    ('renamed here', [_ann], () => rename('Ann', 'Mine'), [_ann], 1),
    (
      'renamed, beside a scan',
      [_ann],
      () => another(const PdfSource(origin: PdfOrigin.scan)),
      [(101, 'New', 'ann')],
      1,
    ),
    (
      'renamed, beside a whole file',
      [_ann],
      () => another(
        PdfSource(
          origin: PdfOrigin.otherApp,
          from: OtherApp.mobileSheets.name,
          name: 'Whole.pdf',
        ),
      ),
      [(101, 'New', 'ann')],
      1,
    ),
    // Its title tells it from the others.
    ('the last of two', [_ann, _bob], nothing, [_bob], 1),
    ('both', [_ann, _bob], nothing, [_ann, _bob], 1),
    ('the last, other trashed', [_ann, _bob], () => trash('Ann'), [_bob], 1),
    // Not certain.
    ('a third', [_ann, _bob], nothing, [_carol], 0),
    ('a third, no sources', [_ann, _bob], noSources, [_carol], 0),
    ('two new', [_ann, _bob], nothing, [_carol, (110, 'Dan', 'dan')], 0),
    ('the first', [_ann, _bob], nothing, [_ann], 0),
    (
      'a third, first renamed',
      [_ann, _bob],
      () => rename('Ann', 'X'),
      [_carol],
      0,
    ),
    (
      'a third, last renamed',
      [_ann, _bob],
      () => rename('Bob', 'X'),
      [_carol],
      0,
    ),
    ('a third, first trashed', [_ann, _bob], () => trash('Ann'), [_carol], 0),
    ('a third, first erased', [_ann, _bob], () => erase('Ann'), [_carol], 0),
    ('a third, last trashed', [_ann, _bob], () => trash('Bob'), [_carol], 0),
    (
      'a third, first edited',
      [_ann, _bob],
      () => editPages('Ann'),
      [_carol],
      0,
    ),
    ('a third, last edited', [_ann, _bob], () => editPages('Bob'), [_carol], 0),
    (
      'a third, beside one of unknown origin',
      [_bob],
      () => another(null),
      [_carol],
      0,
    ),
    (
      'the first, last renamed to it',
      [_ann, _bob],
      () {
        rename('Ann', 'X');
        rename('Bob', 'Ann');
      },
      [_ann],
      0,
    ),
    ('twins', [_ann, _twin], nothing, [_ann], 0),
    (
      'twins, first renamed',
      [_ann, _twin],
      () => rename('Ann', 'Ann 1'),
      [_ann],
      0,
    ),
    ('twins, first trashed', [_ann, _twin], () => trash('Ann'), [_ann], 0),
  ];
  for (final (name, first, change, then, found) in cases) {
    test('imported by an earlier version: $name', () async {
      await import(first);
      change();
      forget();
      final result = await import(then);
      expect((result.duplicates, result.scores), (found, then.length - found));
      final again = await import(then);
      expect((again.duplicates, again.scores), (then.length, 0));
      for (final s in Library.shared.scores) {
        expect(
          {for (final m in ScoreMarks.of(s.id).bookmarks) m.title},
          hasLength(lessThan(2)),
          reason: s.title,
        );
      }
    });
  }

  test('one remembered by its title only may be a trashed twin', () async {
    await import([_ann, _twin]);
    trash('Ann');
    expect((await import([(109, 'Ann', 'ann')])).scores, 1);
  });

  test('one remembered by its title only may be an older twin', () async {
    await import([_ann, _twin]);
    forget();
    expect((await import([_ann])).scores, 1);
    expect((await import([_ann])).scores, 0);
    expect((await import([(109, 'Ann', 'ann 2')])).scores, 1);
  });

  test('one remembered by its title only may be a renamed twin', () async {
    await import([_ann, _twin]);
    forget();
    expect((await import([_ann])).scores, 1);
    rename('Ann', 'Mine');
    rename('Ann', 'Yours');
    expect((await import([(109, 'Ann', 'ann 2')])).scores, 1);
  });
}
