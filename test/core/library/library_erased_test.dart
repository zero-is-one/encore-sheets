import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/draft_folder.dart';
import 'package:encore_sheets/features/trash/trash.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    DraftFolder.reset();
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

  test('an erased score’s PDF doesn’t come back from a save that failed '
      'before', () async {
    final s = add('Gone');
    final pdf = AppStorage.file('scores/${s.id}.pdf')
      ..createSync(recursive: true);
    Library.shared.update(s.copyWith(file: 'scores/${s.id}.pdf'));
    File('${pdf.path}.before.tmp').writeAsStringSync('old');
    Library.shared
      ..trashScores([s.id])
      ..emptyTrash();
    await AppStorage.flush();
    await Library.load();
    expect(pdf.parent.listSync(), isEmpty);
  });

  for (final (how, erase) in [
    ('Empty Trash', (int id) => Library.shared.emptyTrash()),
    ('being erased', (int id) => Library.shared.eraseFromTrash(id)),
    (
      'expiring',
      (int id) {
        final j = Library.shared.toJson();
        final t = ((j['trash']! as List).single as Map)
          ..['deletedAt'] = DateTime.now()
              .subtract(const Duration(days: Library.keepDays + 1))
              .toIso8601String();
        (t['score'] as Map).remove('updatedAt');
        Library.shared = Library.fromJson(j)..purgeExpired();
      },
    ),
  ]) {
    test('a score’s unsaved pages go with it on $how', () async {
      final kept = add('Kept'), gone = add('Gone');
      for (final s in [kept, gone]) {
        await DraftFolder.pagesOf(s.uid).put(
          const {},
          files: {
            'file-1': Uint8List.fromList([1]),
          },
        );
      }
      Library.shared.trashScores([gone.id]);
      expect(await DraftFolder.pagesOf(gone.uid).read(), isNotNull);
      erase(gone.id);
      expect(await DraftFolder.pagesOf(gone.uid).readFile('file-1'), isNull);
      expect(await DraftFolder.pagesOf(kept.uid).read(), isNotNull);
    });
  }

  test('a score that expires in the Trash leaves its setlists', () async {
    var lib = Library.shared;
    final kept = add('Kept');
    final gone = add('Gone');
    lib
      ..saveSetlist(
        Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: [gone.id, kept.id]),
      )
      ..trashScores([gone.id]);
    final j = lib.toJson();
    final t = ((j['trash']! as List).single as Map)
      ..['deletedAt'] = DateTime.now()
          .subtract(const Duration(days: Library.keepDays + 1))
          .toIso8601String();
    (t['score'] as Map).remove('updatedAt');
    lib = Library.shared = Library.fromJson(j)..purgeExpired();
    expect(lib.trash, isEmpty);
    expect(lib.setlists.single.scoreIds, [kept.id]);
  });

  test('a deletion synced late gets its days in the Trash from then', () async {
    final s = add('Late');
    final l = Library.shared.saveSetlist(
      const Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: []),
    );
    final deleted = DateTime.now().subtract(
      const Duration(days: Library.keepDays + 10),
    );
    Library.shared
      ..trashSyncedScore(s.uid, deleted)
      ..trashSyncedSetlist(l.uid, deleted)
      ..syncApplied();
    await AppStorage.flush();
    await Library.load();
    final lib = Library.shared;
    expect(lib.trash.single.deletedAt, deleted);
    expect(lib.trashedSetlists.single.deletedAt, deleted);
    expect(Trash.shared.items.single.daysLeft, Library.keepDays);
    expect(Trash.shared.setlists.single.daysLeft, Library.keepDays);

    // Once those are over, sync still hears when it was deleted.
    final j = lib.toJson();
    for (final kind in ['trash', 'setlistTrash']) {
      final t = ((j[kind]! as List).single as Map)
        ..['arrivedAt'] = DateTime.now()
            .subtract(const Duration(days: Library.keepDays + 1))
            .toIso8601String();
      for (final item in ['score', 'setlist']) {
        (t[item] as Map?)
          ?..remove('addedAt')
          ..remove('updatedAt');
      }
    }
    final later = Library.shared = Library.fromJson(j)..purgeExpired();
    expect(later.trash, isEmpty);
    expect(later.trashedSetlists, isEmpty);
    expect(later.erasedScores, {s.uid: deleted});
    expect(later.erasedSetlists, {l.uid: deleted});
  });

  test('what was deleted while the clock was behind gets its days once it is '
      'right again', () async {
    final s = add('Waltz');
    final l = Library.shared.saveSetlist(
      const Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: []),
    );
    Library.shared
      ..trashScores([s.id])
      ..deleteSetlist(l.id);
    final j = Library.shared.toJson();
    for (final kind in ['trash', 'setlistTrash']) {
      ((j[kind]! as List).single as Map)['deletedAt'] =
          '2020-01-01T00:00:00.000';
    }
    await Library.replaceWith(Library.fromJson(j));
    await Library.load();
    expect(Trash.shared.items.single.daysLeft, Library.keepDays);
    expect(Trash.shared.setlists.single.daysLeft, Library.keepDays);

    // From then on, not from each launch.
    final since = Library.shared.trash.single.keptSince;
    await AppStorage.flush();
    await Library.load();
    expect(Library.shared.trash.single.keptSince, since);
  });

  test('a recovered score leaves a library deleted meanwhile', () {
    final lib = Library.shared;
    final band = lib.addLibrary('Band');
    final s = add('Waltz');
    expect(s.libraries, [band.uid]);
    lib
      ..trashScores([s.id])
      ..deleteLibrary(band.uid)
      ..recover(s.id);
    expect(lib.byId(s.id).libraries, isEmpty);
    // So the library that's left takes it in when there are two again.
    final first = lib.libraries.single.uid;
    lib.addLibrary('Choir');
    expect(lib.byId(s.id).libraries, [first]);
  });

  test('a recovered score takes the place a setlist kept for it', () {
    final lib = Library.shared;
    final s = add('Waltz');
    lib
      ..trashScores([s.id])
      ..saveSetlist(
        Setlist(
          id: 'new',
          name: 'Gig',
          meta: '',
          scoreIds: const [],
          placeholders: const [(index: 0, note: 'Waltz')],
          waiting: {0: s.uid},
        ),
      )
      ..recover(s.id);
    expect(lib.setlists.single.scoreIds, [s.id]);
    expect(lib.setlists.single.placeholders, isEmpty);
  });

  test('a file that is open is deleted at a later launch', () async {
    Score withPdf(String title) {
      final s = add(title);
      AppStorage.file('scores/${s.id}.pdf')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('pdf');
      Library.shared.update(s.copyWith(file: 'scores/${s.id}.pdf'));
      return Library.shared.byId(s.id);
    }

    final scores = [withPdf('One'), withPdf('Two'), withPdf('Three')];
    File pdf(int i) => AppStorage.file(scores[i].file!);
    await AppStorage.flush();
    Library.shared.trashScores([for (final s in scores) s.id]);
    await AppStorage.flush();
    final open = pdf(1).openSync();
    Library.shared.emptyTrash();
    await AppStorage.flush();
    expect(pdf(0).existsSync(), isFalse);
    expect(pdf(2).existsSync(), isFalse);
    open.closeSync();

    await Library.load();
    expect(Library.shared.trash, isEmpty);
    expect(Library.shared.erasedScores, hasLength(3));
    expect(pdf(1).existsSync(), isFalse);
    // Only Windows keeps an open file.
  }, skip: !Platform.isWindows);

  test("an erased score's recordings go, not those in the audio library", () {
    final s = add('Practiced');
    File take(String name) => AppStorage.file('audio/${s.id}/$name')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('take');
    final own = take('take_1.m4a');
    final shared = take('take_2.m4a');
    AppStorage.write('practice/${s.id}', {
      'takes': [
        {'name': 'Take 1', 'ms': 1, 'path': 'audio/${s.id}/take_1.m4a'},
      ],
    });
    AppStorage.write('audio/library', {
      'items': [
        {'id': 'a', 'name': 'Take 2', 'file': 'audio/${s.id}/take_2.m4a'},
      ],
    });
    Library.shared.trashScores([s.id]);
    expect(own.existsSync(), isTrue);
    Library.shared.emptyTrash();
    expect(own.existsSync(), isFalse);
    expect(shared.existsSync(), isTrue);
    expect(AppStorage.read('practice/${s.id}'), isNull);
  });

  test('erasing scores keeps the place in the setlist being played', () {
    final lib = Library.shared;
    final s = [for (final t in 'ABCD'.split('')) add(t)];
    final l = lib.saveSetlist(
      Setlist(
        id: 'new',
        name: 'Gig',
        meta: '',
        scoreIds: [for (final x in s) x.id],
      ),
    );
    lib
      ..play(l.id, 3)
      ..trashScores([s[0].id])
      ..emptyTrash();
    expect(lib.activeSetlist!.resumeEntry!.score.title, 'C');
    expect(lib.lastPosition, 2);
    // Left at the erased one: the one after it.
    lib
      ..trashScores([s[2].id])
      ..emptyTrash();
    expect(lib.activeSetlist!.resumeEntry!.score.title, 'D');
  });

  test('a respelled tag keeps its new spelling', () async {
    Future<void> tag(int id, String tag) async {
      final lib = Library.shared;
      lib.update(lib.byId(id).copyWith(tags: [tag]));
      await AppStorage.flush();
    }

    final a = add('A'), b = add('B');
    await tag(a.id, 'Noel');
    await tag(b.id, 'Noel');
    await tag(a.id, 'Noël');
    await tag(b.id, 'Noël');
    await Library.load();
    expect(Library.shared.byId(a.id).tags, ['Noël']);
    expect(Library.shared.byId(b.id).tags, ['Noël']);
    // Another score with the old spelling doesn't change these.
    final c = add('C');
    await tag(c.id, 'NOEL');
    await Library.load();
    expect(Library.shared.byId(a.id).tags, ['Noël']);
  });
}
