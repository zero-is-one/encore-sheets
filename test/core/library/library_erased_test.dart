import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore-erased-');
    await AppStorage.init(dir: tmp);
    await Library.load();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    await tmp.delete(recursive: true);
  });

  Score add(String title, {DateTime? trashedAt}) {
    final lib = Library.shared;
    final s = Score(id: lib.nextScoreId, title: title);
    lib.add(s);
    return lib.byId(s.id);
  }

  test("a new score never takes an erased one's id", () async {
    add('Kept');
    final gone = add('Gone');
    Library.shared
      ..trashScores([gone.id])
      ..emptyTrash();
    expect(Library.shared.nextScoreId, greaterThan(gone.id));
    await AppStorage.flush();
    await Library.load();
    expect(Library.shared.nextScoreId, greaterThan(gone.id));
  });

  test('a score that expires in the Trash leaves its setlists', () async {
    final lib = Library.shared;
    final kept = add('Kept');
    final gone = add('Gone');
    lib
      ..saveSetlist(
        Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: [gone.id, kept.id]),
      )
      ..trashSyncedScore(
        gone.uid,
        DateTime.now().subtract(const Duration(days: Library.keepDays + 1)),
      )
      ..purgeExpired();
    expect(lib.trash, isEmpty);
    expect(lib.setlists.single.scoreIds, [kept.id]);
  });
}
