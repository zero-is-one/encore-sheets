import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show CouldNotRollBackException;
import 'package:encore_sheets/core/error_log.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart' show LibraryDb;
import 'package:encore_sheets/core/storage/disk_space.dart';
import 'package:encore_sheets/core/storage/save_reserve.dart';
import 'package:encore_sheets/core/storage/save_trouble.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory tmp;
  final trouble = SaveTrouble.shared;
  final print = debugPrint;
  const mb = 1024 * 1024;

  setUp(() async {
    debugPrint = (_, {wrapWidth}) {};
    SaveTrouble.retryEvery = const Duration(milliseconds: 60);
    SaveTrouble.lookEvery = const Duration(milliseconds: 60);
    SaveReserve.bytes = mb;
    DiskSpace.fake = (_) => 1000 * mb;
    ErrorLog.reset();
    tmp = await Directory.systemTemp.createTemp('save_trouble');
    ErrorLog.openIn(tmp);
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    await AppStorage.flush();
  });

  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    ErrorLog.reset();
    DiskSpace.fake = null;
    SaveReserve.bytes = 20 * mb;
    SaveTrouble.retryEvery = const Duration(seconds: 4);
    SaveTrouble.lookEvery = const Duration(seconds: 20);
    debugPrint = print;
    await tmp.delete(recursive: true);
  });

  Future<void> run(String sql) => Library.database!.customStatement(sql);

  /// Makes every write to [table] fail, until [mend].
  Future<void> breakTable(String table, {String how = 'ABORT'}) async {
    for (final on in ['INSERT', 'UPDATE', 'DELETE']) {
      await run(
        'CREATE TRIGGER broken_${table}_$on BEFORE $on ON $table '
        "BEGIN SELECT RAISE($how, 'broken'); END",
      );
    }
  }

  Future<void> mend(String table) async {
    for (final on in ['INSERT', 'UPDATE', 'DELETE']) {
      await run('DROP TRIGGER broken_${table}_$on');
    }
  }

  Future<void> until(bool Function() done) async {
    final limit = DateTime.now().add(const Duration(seconds: 10));
    while (!done()) {
      if (DateTime.now().isAfter(limit)) fail('Timed out');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  /// What another connection finds.
  List<Map<String, Object?>> onDisk(String sql) {
    final db = sqlite3.open(
      AppStorage.file(LibraryDb.fileName).path,
      mode: OpenMode.readOnly,
    );
    try {
      return [
        for (final r in db.select(sql)) {...r},
      ];
    } finally {
      db.close();
    }
  }

  List<Object?> ink(int score) => [
    for (final r in onDisk(
      'SELECT json FROM ink_pages WHERE score_id = $score ORDER BY page',
    ))
      jsonDecode(r['json']! as String),
  ];

  test('a failed ink save warns, tries again by itself, and the newest '
      'version wins', () async {
    await breakTable('ink_pages');
    AppStorage.write('ink/901', {
      '0': ['first'],
    });
    await until(() => trouble.unsaved);
    expect(trouble.cause, SaveCause.other);
    expect(ink(901), isEmpty);

    // Changed while it keeps failing.
    AppStorage.write('ink/901', {
      '0': ['second'],
    });
    await Future<void>.delayed(const Duration(milliseconds: 600));
    AppStorage.writeParts(
      'ink/901',
      whole: () => {
        '0': ['second'],
        '1': ['third'],
      },
      part: (key) => key == '1' ? ['third'] : ['second'],
      keys: ['1'],
    );
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(trouble.unsaved, isTrue);

    await mend('ink_pages');
    await until(() => !trouble.active);
    expect(ink(901), [
      ['second'],
      ['third'],
    ]);
    // Once, however many tries, and only what kind of document it was.
    final log = ErrorLog.entries();
    expect('saving ink: '.allMatches(log), hasLength(1));
    expect(log, isNot(contains('901')));
  });

  test('an error that rolled back by itself still says why', () async {
    await breakTable('ink_pages', how: 'ROLLBACK');
    AppStorage.write('ink/902', {
      '0': ['a'],
    });
    await AppStorage.flush();
    expect(trouble.unsaved, isTrue);
    expect(ErrorLog.entries(), contains('SqliteException'));
    await mend('ink_pages');
    await until(() => !trouble.active);
    expect(ink(902), hasLength(1));
  });

  test('a document that cannot be saved never holds up the others', () async {
    await breakTable('ink_pages');
    AppStorage.write('ink/903', {
      '0': ['a'],
    });
    AppStorage.write('marks/903', {'n': 1});
    await AppStorage.flush();
    expect(trouble.unsaved, isTrue);
    expect(
      onDisk(
        "SELECT * FROM score_docs WHERE score_id = 903 AND kind = 'marks'",
      ),
      hasLength(1),
    );
    await mend('ink_pages');
    await until(() => !trouble.active);
  });

  test('a document removed while it is not saved stays away', () async {
    await breakTable('ink_pages');
    AppStorage.write('ink/904', {
      '0': ['a'],
    });
    await AppStorage.flush();
    expect(trouble.unsaved, isTrue);
    AppStorage.remove('ink/904');
    await mend('ink_pages');
    await until(() => !trouble.active);
    await AppStorage.flush();
    expect(AppStorage.read('ink/904'), isNull);
    expect(ink(904), isEmpty);
  });

  test('a failed delete is tried again', () async {
    AppStorage.write('ink/905', {
      '0': ['a'],
      '1': ['b'],
    });
    await AppStorage.flush();
    await breakTable('ink_pages');
    AppStorage.remove('ink/905');
    await until(() => trouble.unsaved);
    expect(AppStorage.read('ink/905'), isNull);
    expect(ink(905), hasLength(2));
    await mend('ink_pages');
    await until(() => !trouble.active);
    expect(ink(905), isEmpty);
  });

  test('a failed library save warns, tries again by itself, and the '
      'newest version wins', () async {
    final lib = Library.shared;
    final s = lib.scores.first;
    String title() =>
        onDisk('SELECT title FROM scores WHERE id = ${s.id}').single['title']!
            as String;
    await breakTable('scores');
    lib.update(lib.byId(s.id).copyWith(title: 'First'));
    await until(() => trouble.unsaved);
    expect(title(), s.title);
    lib.update(lib.byId(s.id).copyWith(title: 'Second'));
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(trouble.unsaved, isTrue);
    await mend('scores');
    await until(() => !trouble.active);
    expect(title(), 'Second');
    expect(
      onDisk('SELECT id FROM scores WHERE trashed_at IS NULL'),
      hasLength(lib.scores.length),
    );
    expect('saving the library: '.allMatches(ErrorLog.entries()), hasLength(1));
  });

  group('a full disk', () {
    /// Lets the database grow no more: SQLite's own "full" error.
    Future<void> fill() async {
      await run('PRAGMA max_page_count = 1');
    }

    Future<void> empty() => run('PRAGMA max_page_count = 1000000');

    final big = ['x' * 200000];

    test('releases the space set aside, and the save succeeds at once; '
        'the warning stays until there is room', () async {
      SaveTrouble.retryEvery = const Duration(minutes: 5);
      await SaveReserve.make();
      expect(SaveReserve.file!.lengthSync(), mb);
      DiskSpace.fake = (_) => 2 * mb;
      await fill();
      // The room comes from the file: gone, the database can grow.
      var unsaved = false;
      void watch() {
        unsaved |= trouble.unsaved;
        if (!SaveReserve.file!.existsSync()) empty();
      }

      trouble.addListener(watch);
      addTearDown(() => trouble.removeListener(watch));
      AppStorage.write('ink/906', {'0': big});
      await until(() => trouble.low);
      expect(unsaved, isTrue);
      expect(trouble.cause, SaveCause.full);
      expect(ink(906), [big]);
      // Not made again while room is short.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(trouble.low, isTrue);
      expect(SaveReserve.file!.existsSync(), isFalse);

      DiskSpace.fake = (_) => 1000 * mb;
      await until(() => !trouble.active);
      await until(() => SaveReserve.file!.existsSync());
    });

    test('is known through the background connection', () async {
      await fill();
      AppStorage.write('ink/907', {'0': big});
      await AppStorage.flush();
      expect(trouble.unsaved, isTrue);
      expect(trouble.cause, SaveCause.full);
      expect(ErrorLog.entries(), contains('SqliteException(13)'));
      await empty();
      await until(() => !trouble.active);
      expect(ink(907), [big]);
      await until(() => SaveReserve.file!.existsSync());
    });

    test('is known by each platform\'s codes', () {
      FileSystemException file(int code) =>
          FileSystemException('write', 'a', OSError('', code));
      for (final code in [39, 112]) {
        expect(isStorageFull(file(code), windows: true), isTrue);
      }
      expect(isStorageFull(file(28), windows: true), isFalse);
      expect(isStorageFull(file(28), windows: false, apple: false), isTrue);
      expect(isStorageFull(file(122), windows: false, apple: false), isTrue);
      expect(isStorageFull(file(28), windows: false, apple: true), isTrue);
      expect(isStorageFull(file(69), windows: false, apple: true), isTrue);
      expect(isStorageFull(file(13), windows: false, apple: false), isFalse);
      final full = SqliteException(extendedResultCode: 13, message: 'full');
      expect(
        isStorageFull(
          CouldNotRollBackException(full, StackTrace.empty, StateError('')),
        ),
        isTrue,
      );
      expect(isStorageFull(const FormatException()), isFalse);
    });
  });

  group('the space set aside', () {
    test('sits beside the library, whole', () async {
      await SaveReserve.make();
      expect(SaveReserve.file!.parent.path, AppStorage.root!.parent.path);
      expect(SaveReserve.file!.lengthSync(), mb);
      expect(File('${SaveReserve.file!.path}.tmp').existsSync(), isFalse);
    });

    test('is not made with little room', () async {
      DiskSpace.fake = (_) => 4 * mb;
      await SaveReserve.make();
      expect(SaveReserve.file!.existsSync(), isFalse);
    });

    test('that cannot be made never throws', () async {
      Directory('${SaveReserve.file!.path}.tmp').createSync();
      await SaveReserve.make();
      expect(SaveReserve.file!.existsSync(), isFalse);
      expect(SaveReserve.release(), isFalse);
    });

    test('released while it is being made, is not', () async {
      final making = SaveReserve.make();
      SaveReserve.release();
      await making;
      expect(SaveReserve.file!.existsSync(), isFalse);
      expect(File('${SaveReserve.file!.path}.tmp').existsSync(), isFalse);
    });
  });

  test('a settings file that fails keeps the old one, then holds the newest '
      'settings', () async {
    final f = File('${tmp.path}/some.json')..writeAsStringSync('{"n":0}');
    final inTheWay = Directory('${f.path}.tmp')..createSync();
    var n = 1;
    saveJsonFile(f, 'saving settings', () => {'n': n});
    expect(trouble.holds(f.path), isTrue);
    expect(f.readAsStringSync(), '{"n":0}');
    n = 2;
    inTheWay.deleteSync();
    await until(() => !trouble.active);
    expect(f.readAsStringSync(), '{"n":2}');
  });

  test('free space is read from the system', () async {
    DiskSpace.fake = null;
    final free = await DiskSpace.freeAt('${tmp.path}/not/there/yet');
    expect(free, greaterThan(0));
  });
}
