import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:archive/archive.dart';
import 'package:encore_sheets/core/known_problem.dart';
import 'package:encore_sheets/core/l10n/friendly_error.dart';
import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/backup_parts.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart' show LibraryDb;
import 'package:encore_sheets/core/storage/library_arrival.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' show Image, encodePng;
import 'package:sqlite3/sqlite3.dart';

/// Writes each document.
void _put(Map<String, Map<String, Object?>> docs) {
  for (final MapEntry(:key, :value) in docs.entries) {
    AppStorage.write(key, value);
  }
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_backup');
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
  });

  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    await tmp.delete(recursive: true);
  });

  test('a full backup restores the library and its PDFs', () async {
    final count = Library.shared.scores.length;
    await AppStorage.file('scores/1.pdf').create(recursive: true);
    await AppStorage.file('scores/1.pdf').writeAsString('pdf');
    final zip = await Backups.create(full: true);

    // Lose a score and the PDF, then restore.
    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    AppStorage.file('scores/1.pdf').deleteSync();
    await Backups.restore(zip);

    expect(Library.shared.scores, hasLength(count));
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'pdf');
    // Restoring took a snapshot first.
    expect(await Backups.snapshots(), isNotEmpty);
  });

  test(
    'what is in the Trash of an old backup gets all its days again',
    () async {
      final day = DateTime.now().subtract(const Duration(days: 40));
      AppStorage.file('scores/2.pdf')
        ..createSync(recursive: true)
        ..writeAsStringSync('pdf');
      await Library.replaceWith(
        Library.fromJson({
          'scores': [const Score(id: 1, title: 'One', composer: '').toJson()],
          'trash': [
            {
              'score': const Score(
                id: 2,
                title: 'Two',
                composer: '',
                file: 'scores/2.pdf',
              ).toJson(),
              'deletedAt': day.toIso8601String(),
            },
          ],
          'setlistTrash': [
            {
              'setlist': const Setlist(
                id: 's',
                name: 'Old',
                meta: '',
                scoreIds: [],
              ).toJson(),
              'deletedAt': day.toIso8601String(),
            },
          ],
        }),
      );
      final out = File('${tmp.path}/old.zip');
      await Backups.writeFull(out);

      await Backups.restoreFile(out);
      // Also after closing the app.
      for (var i = 0; i < 2; i++) {
        final kept = Library.shared.trash.single;
        expect(kept.score.title, 'Two');
        expect(kept.deletedAt, day);
        expect(DateTime.now().difference(kept.keptSince).inHours, 0);
        expect(Library.shared.trashedSetlists.single.setlist.name, 'Old');
        expect(AppStorage.file('scores/2.pdf').existsSync(), isTrue);
        expect(LibraryArrival.isHere, isFalse);
        await Library.load();
      }
    },
  );

  test('work begun before a restore does not write over what it brought '
      'back', () async {
    final pdf = await imagesToPdf([encodePng(Image(width: 40, height: 60))]);
    final zip = await Backups.create(full: true);
    final old = Library.shared;
    final before = await old.importPdf(pdf, fileName: 'Late.pdf');
    await Backups.restore(zip);
    final restored = Library.shared;
    AppStorage.file('scores/${before.id}.pdf')
      ..createSync(recursive: true)
      ..writeAsStringSync('restored');

    await expectLater(
      old.importPdf(pdf, fileName: 'Later.pdf'),
      throwsA(isA<LibraryGone>()),
    );
    await expectLater(old.replacePdf(before, pdf), throwsA(isA<LibraryGone>()));
    old
      ..update(before.copyWith(title: 'Changed'))
      ..stampSections(before.id, [ScoreSection.details])
      ..batch(() => old.touch());
    await AppStorage.flush();

    expect(
      AppStorage.file('scores/${before.id}.pdf').readAsStringSync(),
      'restored',
    );
    await Library.load();
    expect(
      [for (final s in Library.shared.scores) s.title],
      [for (final s in restored.scores) s.title],
    );
  });

  test('a PDF replaced while a backup file is made goes in with its own '
      'score', () async {
    final pdf = AppStorage.file('scores/900.pdf')
      ..createSync(recursive: true)
      ..writeAsStringSync('before');
    const score = Score(id: 900, title: 'One', file: 'scores/900.pdf');
    Library.shared.add(score);
    await AppStorage.flush();
    // As soon as the library in it is being copied.
    var edited = false;
    final looking = Timer.periodic(const Duration(milliseconds: 1), (t) {
      final copying = tmp.listSync().any(
        (e) => e.uri.pathSegments.last.startsWith('library-backup-'),
      );
      if (!copying) return;
      t.cancel();
      edited = true;
      pdf.writeAsStringSync('rearranged');
      Library.shared.update(score.copyWith(pages: 7));
    });
    addTearDown(looking.cancel);
    final out = File('${tmp.path}/b.zip');
    final bytes = await Backups.writeFull(out);
    expect(edited, isTrue);
    expect(bytes, out.lengthSync());

    await Backups.restoreFile(out);
    expect(pdf.readAsStringSync(), 'rearranged');
    expect(Library.shared.byId(900).pages, 7);
  });

  test('what a recovery left behind goes at the next launch', () {
    final zip = File('${tmp.path}/${Backups.recoveryZip}')..createSync();
    final files = Directory('${zip.path}.files')..createSync();
    final mine = File('${tmp.path}/mine.zip')..createSync();
    Backups.clearCopies();
    expect(zip.existsSync(), isFalse);
    expect(files.existsSync(), isFalse);
    expect(mine.existsSync(), isTrue);
  });

  test('recordings stay when the backup left them out', () async {
    AppStorage.file('audio/1/take.m4a')
      ..createSync(recursive: true)
      ..writeAsStringSync('take');
    final out = File('${tmp.path}/b.zip');
    await Backups.writeFull(out, audio: false);
    await Backups.restoreFile(out);
    expect(AppStorage.file('audio/1/take.m4a').readAsStringSync(), 'take');
  });

  test('recordings made since go when the backup held them all', () async {
    final out = File('${tmp.path}/b.zip');
    await Backups.writeFull(out);
    AppStorage.file('audio/1/take.m4a').createSync(recursive: true);
    await Backups.restoreFile(out);
    expect(AppStorage.file('audio/1/take.m4a').existsSync(), isFalse);
  });

  test('without the settings, none of them change', () async {
    final docs = [
      'tuning',
      'print_options',
      'ensemble',
      'setlist-browse',
      'score-browse',
    ];
    _put({
      for (final d in docs) d: {'v': 1},
    });
    final out = File('${tmp.path}/b.zip');
    await Backups.writeFull(out);
    _put({
      for (final d in docs) d: {'v': 2},
      'sync_peers': {'p': <String, Object?>{}},
    });
    await Backups.restoreFile(out, settings: false);
    for (final d in docs) {
      expect(AppStorage.read(d), {'v': 2}, reason: d);
    }
    expect(AppStorage.read('sync_peers'), contains('p'));
  });

  test('a backup written to a file restores, and can leave settings '
      'out', () async {
    AppStorage.write('prefs', {'theme': 'mine'});
    await AppStorage.file('scores/1.pdf').create(recursive: true);
    await AppStorage.file('scores/1.pdf').writeAsString('pdf');
    final out = File('${tmp.path}/b.zip');
    final bytes = await Backups.writeFull(out, settings: false);
    expect(bytes, out.lengthSync());

    AppStorage.write('prefs', {'theme': 'now'});
    AppStorage.file('scores/1.pdf').deleteSync();
    await Backups.restoreFile(out);

    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'pdf');
    // The backup had no settings, so this device's stayed.
    expect(AppStorage.read('prefs')?['theme'], 'now');
  });

  test('app settings and bindings each go in, or stay, on their own; '
      'per-score MIDI stays with the library', () async {
    _put({
      'prefs': {
        'theme': 'old',
        'keys': {'next': 'old'},
      },
      'midi': {
        'bindings': {'next': 'old'},
        'scores': {
          '1': {'output': 'old'},
        },
      },
      'ai': {'servers': 'old'},
      'device': {'id': 'this-one'},
    });
    final out = File('${tmp.path}/b.zip');
    await Backups.writeFull(out, settings: false);
    expect((await Backups.infoOf(out)).parts, {BackupPart.bindings});

    _put({
      'prefs': {
        'theme': 'now',
        'keys': {'next': 'now'},
      },
      'midi': {
        'bindings': {'next': 'now'},
        'scores': {
          '1': {'output': 'now'},
        },
      },
      'ai': {'servers': 'now'},
      'device': {'id': 'other'},
    });
    await Backups.restoreFile(out);

    // Not in the backup: this device's settings stay.
    expect(AppStorage.read('prefs')?['theme'], 'now');
    expect(AppStorage.read('ai')?['servers'], 'now');
    // In it: the bindings, the keyboard keys among them.
    expect(AppStorage.read('prefs')?['keys'], {'next': 'old'});
    expect(AppStorage.read('midi')?['bindings'], {'next': 'old'});
    expect((AppStorage.read('midi')?['scores'] as Map?)?['1'], {
      'output': 'old',
    });
    // The device's identity is never replaced.
    expect(AppStorage.read('device')?['id'], 'other');

    // Leaving the bindings out keeps this device's, but the library's
    // per-score MIDI still comes back.
    await Backups.writeFull(out);
    expect((await Backups.infoOf(out)).parts, BackupPart.values.toSet());
    _put({
      'prefs': {
        'theme': 'later',
        'keys': {'next': 'later'},
      },
      'midi': {
        'bindings': {'next': 'later'},
        'scores': {
          '1': {'output': 'later'},
        },
      },
    });
    await Backups.restoreFile(out, bindings: false);
    expect(AppStorage.read('prefs')?['theme'], 'now');
    expect(AppStorage.read('prefs')?['keys'], {'next': 'later'});
    expect(AppStorage.read('midi')?['bindings'], {'next': 'later'});
    expect((AppStorage.read('midi')?['scores'] as Map?)?['1'], {
      'output': 'old',
    });
  });

  test('AI assistants stay on their device, whatever an older backup '
      'holds', () async {
    AppStorage.write('ai', {
      'enabled': true,
      'assistants': [
        {'name': 'revoked since'},
      ],
    });
    final out = File('${tmp.path}/b.zip');
    await Backups.writeFull(out);
    final archive = ZipDecoder().decodeBytes(out.readAsBytesSync());
    expect(archive.findFile('ai.json'), isNull);

    archive.addFile(
      ArchiveFile.bytes(
        'ai.json',
        AppStorage.file('ai.json').readAsBytesSync(),
      ),
    );
    out.writeAsBytesSync(ZipEncoder().encodeBytes(archive));
    AppStorage.write('ai', {'enabled': false, 'assistants': <Object?>[]});
    await Backups.restoreFile(out);
    expect(AppStorage.read('ai'), {'enabled': false, 'assistants': isEmpty});
  });

  test('a snapshot that fails leaves nothing; one cut short goes at '
      'launch', () async {
    final f = AppStorage.file('audio/1/take.m4a');
    await f.create(recursive: true);
    // Gone between listing the files and zipping them.
    bool include(String path) {
      if (path == 'audio/1/take.m4a') f.deleteSync();
      return true;
    }

    await expectLater(
      Backups.snapshot(Backups.daily, include: include),
      throwsA(isA<FileSystemException>()),
    );
    expect(await Backups.snapshots(), isEmpty);
    final dir = Directory('${AppStorage.root!.parent.path}/snapshots');
    expect(dir.listSync(), isEmpty);

    await Backups.snapshot(Backups.daily);
    final cut = File('${dir.path}/1_1_Daily.zip.partial')..createSync();
    expect(await Backups.snapshots(), hasLength(1));
    Backups.clearCopies();
    expect(cut.existsSync(), isFalse);
    expect(await Backups.snapshots(), hasLength(1));
  });

  test('older backups: settings true or false, bindings always', () {
    expect(BackupContents.fromInfo({'settings': true}), {
      BackupPart.settings,
      BackupPart.bindings,
    });
    expect(BackupContents.fromInfo({'settings': false}), {BackupPart.bindings});
    expect(
      BackupContents.fromInfo({'settings': false, 'bindings': false}),
      isEmpty,
    );
  });

  test('the copy before a restore holds the recordings it takes out or '
      'changes, and gives them back', () async {
    void put(String path, String text) => AppStorage.file(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(text);
    String? read(String path) {
      final f = AppStorage.file(path);
      return f.existsSync() ? f.readAsStringSync() : null;
    }

    put('audio/1/same.m4a', 'same');
    put('audio/1/track.m4a', 'old');
    final out = File('${tmp.path}/b.zip');
    await Backups.writeFull(out);
    put('audio/1/track.m4a', 'new');
    put('audio/1/take.m4a', 'take');
    put('thumbs/1.png', 'picture');
    await Backups.restoreFile(out);
    expect(read('audio/1/track.m4a'), 'old');
    expect(read('audio/1/take.m4a'), isNull);

    final copy = (await Backups.snapshots()).single.file;
    final names = [
      for (final f in ZipDecoder().decodeBytes(copy.readAsBytesSync()).files)
        if (!f.name.endsWith('.json') && !f.name.endsWith('.db')) f.name,
    ];
    expect(names, unorderedEquals(['audio/1/track.m4a', 'audio/1/take.m4a']));

    await Backups.restoreFile(copy);
    expect(read('audio/1/same.m4a'), 'same');
    expect(read('audio/1/track.m4a'), 'new');
    expect(read('audio/1/take.m4a'), 'take');
    // Undoing it kept what that replaced, in turn.
    final undone = (await Backups.snapshots()).first.file;
    final track = ZipDecoder()
        .decodeBytes(undone.readAsBytesSync())
        .findFile('audio/1/track.m4a');
    expect(utf8.decode(track!.content), 'old');
  });

  test('the copy before a restore holds what a score window hands over as '
      'it closes', () async {
    final zip = await Backups.create(full: true);
    Backups.beforeReplacing = () async =>
        AppStorage.write('practice/1', {'notes': 'typed in the window'});
    addTearDown(() => Backups.beforeReplacing = null);
    await Backups.restore(zip);
    Backups.beforeReplacing = null;
    expect(AppStorage.read('practice/1'), isNull);

    final before = (await Backups.snapshots()).single;
    expect(before.reason, Backups.beforeRestore);
    await Backups.restoreFile(before.file);
    expect(AppStorage.read('practice/1')?['notes'], 'typed in the window');
  });

  test('an older safety copy, with every recording, still restores', () async {
    final f = AppStorage.file('audio/1/take.m4a')
      ..createSync(recursive: true)
      ..writeAsStringSync('take');
    await Backups.snapshot(Backups.beforeSync);
    f.deleteSync();
    await Backups.restoreFile((await Backups.snapshots()).single.file);
    expect(f.readAsStringSync(), 'take');
  });

  test('a backup from a newer version is refused, the library left as it '
      'is', () async {
    final db = File('${tmp.path}/newer.db');
    await Library.copySavedTo(db);
    sqlite3.open(db.path)
      ..execute('PRAGMA user_version = ${LibraryDb.version + 1}')
      ..close();
    final out = File('${tmp.path}/b.zip');
    await Backups.pack(
      out,
      {LibraryDb.fileName: db.path},
      settings: false,
      bindings: false,
    );
    Library.shared.add(const Score(id: 900, title: 'Here', composer: ''));
    await AppStorage.flush();
    await expectLater(Backups.restoreFile(out), throwsA(isA<BackupTooNew>()));
    expect(Library.shared.byId(900).title, 'Here');
    expect(
      friendlyError(
        lookupAppLocalizations(const Locale('en')),
        const BackupTooNew(),
      ),
      contains('newer version'),
    );
  });
}
