import 'dart:io';
import 'dart:ui';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart' show LibraryDb;
import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/windows/score_window_host.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

InkItem _stroke(double y) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF111111),
  width: 2,
  points: [Offset(0.2, y), Offset(0.4, y)],
);

/// What the main app draws while a score window shows the score.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('window_ink');
    await AppStorage.init(dir: dir);
    await Library.load();
    await Library.replaceWith(Library.sample());
    ScoreInk.clearCache(everything: true);
  });
  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache(everything: true);
    WindowMode.scoreWindow = false;
    await dir.delete(recursive: true);
  });

  test('shows, on the pages as they are now', () async {
    final id = Library.shared.scores.first.id;
    // Drawn, then its page moved, in the main app: kept to be put back.
    ScoreInk.of(id)
      ..add(0, _stroke(0.2))
      ..add(0, _stroke(0.6))
      ..remapPages([null, 0]);
    await AppStorage.flush();
    Database open() => sqlite3.open(AppStorage.file(LibraryDb.fileName).path);
    List<Row> saved() {
      final db = open();
      final rows = db.select('SELECT * FROM ink_pages WHERE score_id = ?', [
        id,
      ]);
      db.close();
      return rows.toList();
    }

    final after = saved();
    expect(after, isNotEmpty);
    ScoreInk.of(id)
      ..remapPages([1])
      ..setPage(0, [_stroke(0.2)]);
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache(everything: true);

    WindowMode.scoreWindow = true;
    AppStorage.readOnly = true;
    await AppStorage.init(dir: dir);
    await Library.load();
    final ink = ScoreInk.of(id);
    var painted = 0;
    ink.addListener(() => painted++);
    expect(ink.on(0), hasLength(1));

    final db = open();
    db.execute('DELETE FROM ink_pages WHERE score_id = ?', [id]);
    for (final row in after) {
      db.execute(
        'INSERT INTO ink_pages (${row.keys.join(', ')}) '
        'VALUES (${row.keys.map((_) => '?').join(', ')})',
        row.values,
      );
    }
    db.close();
    await ScoreWindowHost.look();
    expect(ink.on(0), isEmpty);
    expect(ink.on(1), hasLength(2));
    expect(painted, 1);
    // Nothing new: nothing drawn again.
    await ScoreWindowHost.look();
    expect(painted, 1);
  });
}
