import 'dart:io';

import 'package:archive/archive.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/library_recovery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

void main() {
  test('a PDF with a changed byte in the backup replaces none, by a restore '
      'or a recovery', () async {
    final tmp = await Directory.systemTemp.createTemp('encore-changed-');
    final dir = Directory('${tmp.path}/lib')..createSync();
    await AppStorage.init(dir: dir);
    await Library.load();
    addTearDown(() async {
      await Library.close();
      AppStorage.reset();
      await tmp.delete(recursive: true);
    });
    Library.shared.add(
      const Score(id: 1, title: 'Waltz', file: 'scores/1.pdf'),
    );
    final pdf = AppStorage.file('scores/1.pdf')
      ..createSync(recursive: true)
      ..writeAsStringSync('the music as it was');
    final zip = File('${tmp.path}/backup.zip');
    await Backups.writeFull(zip);
    final bytes = await zip.readAsBytes();
    final at = String.fromCharCodes(bytes).indexOf('music as it was');
    bytes[at] ^= 1;
    await zip.writeAsBytes(bytes);
    pdf.writeAsStringSync('the music as it is now');

    await expectLater(Backups.restoreFile(zip), throwsFormatException);
    expect(Library.shared.byId(1).title, 'Waltz');
    expect(pdf.readAsStringSync(), 'the music as it is now');

    await AppStorage.flush();
    await Library.close();
    AppStorage.closeDatabase();
    AppStorage.file('library.db').writeAsStringSync('damaged' * 2000);
    expect(await LibraryRecovery.open(dir: dir), isNotNull);
    await expectLater(
      LibraryRecovery.restore(zip, nameFor: (id) => '$id'),
      throwsFormatException,
    );
    expect(pdf.readAsStringSync(), 'the music as it is now');
  });

  test('restoring a damaged backup leaves the library as it is', () async {
    final tmp = await Directory.systemTemp.createTemp('encore-damaged-');
    await AppStorage.init(dir: Directory('${tmp.path}/lib')..createSync());
    await Library.load();
    addTearDown(() async {
      await Library.close();
      AppStorage.reset();
      await tmp.delete(recursive: true);
    });
    final lib = Library.shared;
    final id = lib.nextScoreId;
    lib.add(Score(id: id, title: 'Waltz', file: 'scores/$id.pdf'));
    final pdf = AppStorage.file('scores/$id.pdf');
    await pdf.parent.create(recursive: true);
    final music = [for (var i = 0; i < 60000; i++) (i * i ~/ 7) % 11];
    await pdf.writeAsBytes(music);
    await AppStorage.flush();
    final zip = File('${tmp.path}/backup.zip');
    await Backups.writeFull(zip);

    // With its PDF compressed, and broken in the middle.
    final from = ZipDecoder().decodeBytes(await zip.readAsBytes());
    final packed = Archive();
    for (final f in from.files) {
      packed.add(ArchiveFile.bytes(f.name, f.content));
    }
    final bytes = ZipEncoder().encodeBytes(packed);
    final name = 'scores/$id.pdf'.codeUnits;
    var at = 0;
    while (!Iterable<int>.generate(name.length)
        .every((i) => bytes[at + i] == name[i])) {
      at++;
    }
    bytes.fillRange(at + name.length + 200, at + name.length + 600, 0xFF);
    await zip.writeAsBytes(bytes);

    await expectLater(Backups.restoreFile(zip), throwsA(anything));
    expect(Library.shared.byId(id).title, 'Waltz');
    expect(await pdf.readAsBytes(), music);

    final stateless = File('${tmp.path}/stateless.db');
    await Library.copySavedTo(stateless);
    sqlite3.open(stateless.path)
      ..execute("DELETE FROM library_state WHERE key = 'state'")
      ..close();
    final unreadable = await stateless.copy('${tmp.path}/unreadable.db');
    sqlite3.open(unreadable.path)
      ..execute("INSERT INTO library_state VALUES ('state', '!')")
      ..close();
    // One without its library, or with one that can't be read or would
    // open empty.
    for (final library in <List<int>?>[
      null,
      [for (var i = 0; i < 9000; i++) i % 251],
      await stateless.readAsBytes(),
      await unreadable.readAsBytes(),
    ]) {
      final bad = Archive()
        ..add(ArchiveFile.bytes('backup.json', '{"full":true}'.codeUnits));
      if (library != null) bad.add(ArchiveFile.bytes('library.db', library));
      await zip.writeAsBytes(ZipEncoder().encodeBytes(bad));
      await expectLater(Backups.restoreFile(zip), throwsFormatException);
      expect(Library.shared.byId(id).title, 'Waltz');
      expect(await pdf.readAsBytes(), music);
    }

    // One that would write outside the library folder.
    for (final path in ['../../out.txt', r'..\out.txt', '/out.txt', 'C:/x']) {
      final bad = Archive()
        ..add(ArchiveFile.bytes(path, [1]))
        ..add(ArchiveFile.bytes('backup.json', '{"full":true}'.codeUnits));
      await zip.writeAsBytes(ZipEncoder().encodeBytes(bad));
      await expectLater(
        Backups.restoreFile(zip),
        throwsFormatException,
        reason: path,
      );
      expect(Library.shared.byId(id).title, 'Waltz');
      expect(await pdf.readAsBytes(), music);
      expect(File('${tmp.path}/out.txt').existsSync(), isFalse);
    }
  });
}
