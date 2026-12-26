import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/library_lock.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/trash/earlier_version_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/slow_disk.dart';

/// Versions kept for a PDF that may never be written.
void main() {
  late Directory tmp;
  late Uint8List pdf;
  final versions = EarlierVersions.shared;

  Future<void> openIn(String name) async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    await AppStorage.init(
      dir: Directory('${tmp.path}/$name')..createSync(recursive: true),
    );
    await Library.load();
  }

  setUpAll(() async {
    await pdfrxInitialize();
    pdf = File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync();
  });

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-pending-');
    await openIn('a');
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    await versions.load();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  List<int> ids() => [for (final v in versions.all) v.id];

  /// A score with as many versions as are kept.
  Future<Score> import() async {
    final s = await Library.shared.importPdf(pdf, fileName: 'Minuet.pdf');
    for (var i = 0; i < EarlierVersions.maxPerScore; i++) {
      await keepEarlierVersion(s);
    }
    return s;
  }

  test('a restore that a sync comes before leaves no version, and the older '
      'ones stay', () async {
    final s = await import();
    final kept = ids();
    // The sync has the library's files until it has put its PDF in.
    final syncing = Completer<void>();
    final sync = LibraryLock.run(() => syncing.future);
    final restoring = expectLater(
      restoreEarlierVersion(versions.all.last),
      throwsA(isA<PagesChanged>()),
    );
    while (versions.all.length == kept.length) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    Library.bumpRevision(s.id);
    syncing.complete();
    await sync;
    await restoring;
    versions.trim();
    expect(ids(), kept);
  });

  group('when the app is ended while pages are saved', () {
    final onePage = [(source: 'self', page: 1, quarterTurns: 0)];

    /// Everything on disk goes to [to], as it is now.
    void copyAll(Directory from, Directory to) {
      to.createSync(recursive: true);
      for (final e in from.listSync()) {
        final path =
            '${to.path}/${e.uri.pathSegments.lastWhere((s) => s != '')}';
        e is Directory
            ? copyAll(e, Directory(path))
            : (e as File).copySync(path);
      }
    }

    /// Ends the app before the PDF of [s] is written, by one that never is.
    Future<void> endWhileSaving(Score s) async {
      await AppStorage.flush();
      final disk = SlowDisk('${s.id}.pdf');
      final saving = expectLater(
        disk.run(() => rewritePages(s, onePage)),
        throwsA(isA<FileSystemException>()),
      );
      await disk.reached;
      copyAll(Directory('${tmp.path}/a'), Directory('${tmp.path}/b'));
      disk.fail();
      await saving;
    }

    test('before the PDF was written, the copy goes and the others '
        'stay', () async {
      final s = await import();
      final kept = ids();
      await endWhileSaving(s);
      await openIn('b');
      expect(ids(), kept);
      await openIn('b');
      expect(ids(), kept);
    });

    test('after it, the copy is a version like the others', () async {
      final s = await import();
      final kept = ids();
      await endWhileSaving(s);
      File('${tmp.path}/b/library/scores/${s.id}.pdf')
          .writeAsBytesSync([...pdf, 10]);
      await openIn('b');
      expect(ids(), hasLength(EarlierVersions.maxPerScore));
      expect(ids().skip(1), kept.take(EarlierVersions.maxPerScore - 1));
      // It's settled.
      File('${tmp.path}/b/library/scores/${s.id}.pdf').writeAsBytesSync(pdf);
      final now = ids();
      await openIn('b');
      expect(ids(), now);
    });

    test('nothing goes while that can’t be told', () async {
      final s = await import();
      final kept = ids();
      await endWhileSaving(s);
      final file = File('${tmp.path}/b/library/scores/${s.id}.pdf')
        ..deleteSync();
      await openIn('b');
      expect(ids().skip(1), kept);
      versions.trim();
      expect(ids().skip(1), kept);
      file.writeAsBytesSync(pdf);
      await openIn('b');
      expect(ids(), kept);
    });
  });
}
