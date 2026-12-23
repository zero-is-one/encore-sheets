import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('a save landing while the library is read is in it whole', () async {
    final tmp = await Directory.systemTemp.createTemp('encore-read-');
    Database? other;
    try {
      await AppStorage.init(dir: tmp);
      await Library.load();
      Library.shared.add(const Score(id: 1, title: 'Study', uid: 'u1'));
      Library.shared.saveSetlist(
        const Setlist(
          id: 'a',
          uid: 'a',
          name: 'Before',
          meta: '',
          scoreIds: [1],
        ),
      );
      await Library.close();
      final file = AppStorage.file('library.db');
      final db = other = sqlite3.open(file.path);
      void save(String sql) => db.execute('BEGIN; $sql COMMIT;');
      for (var wait = 0; wait < 60; wait++) {
        final reading = Library.readFrom(file);
        for (var i = 0; i < wait * 4; i++) {
          await Future<void>.value();
        }
        save(
          "UPDATE setlists SET name = 'After'; "
          'DELETE FROM setlist_entries;',
        );
        final l = (await reading).setlists.single;
        expect((l.name, l.scoreIds.length), anyOf(('Before', 1), ('After', 0)));
        save(
          "UPDATE setlists SET name = 'Before'; "
          'INSERT INTO setlist_entries (setlist_id, position, score_id) '
          "VALUES ('a', 0, 1);",
        );
      }
    } finally {
      other?.close();
      AppStorage.reset();
      await tmp.delete(recursive: true);
    }
  });
}
