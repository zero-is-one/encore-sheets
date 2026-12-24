import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/file_hash.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/library/page_ids.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:encore_sheets/features/sync/backup/backup_peer.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_peer.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../cloud/cloud_peer_test.dart' show FakeDrive;

/// Several devices, one at a time, that sync through one folder.
class Devices {
  Devices() {
    tmp = Directory.systemTemp.createTempSync('encore-devices-');
  }

  late final Directory tmp;
  final drive = FakeDrive();

  static final usual = SyncRules.defaults(SyncMode.cloud);

  Library get lib => Library.shared;
  Score get score => lib.scores.single;

  Future<void> close() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  }

  /// This process becomes device [name].
  Future<void> on(String name) async {
    await AppStorage.flush();
    AppStorage.reset();
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    await AppStorage.init(dir: Directory('${tmp.path}/$name')..createSync());
    await Library.load();
    AudioLibrary.reload();
    SectionStamper.install();
  }

  static Uint8List music(int seed, [int size = 2000]) =>
      Uint8List.fromList(List.generate(size, (i) => i % seed));

  Future<Score> import([int seed = 251]) =>
      lib.importPdf(music(seed), fileName: 'Piece $seed.pdf', pages: 3);

  File pdfOf(Score s) => AppStorage.file(s.file!);

  Score byTitle(String title) => lib.scores.firstWhere((s) => s.title == title);

  /// New pages for [s], as a page edit writes them. [order]: for each, the
  /// one it was (null: a new one).
  Future<void> repage(
    Score s,
    Uint8List bytes, {
    List<int?> order = const [2, 1, 0],
  }) async {
    final before = (await PageIds.now(s))!;
    AppStorage.file(s.file!).writeAsBytesSync(bytes);
    final fresh = PageIds.of(hashBytes(bytes), order.length);
    PageIds.save(s.id, PageIds.moved(before, order, fresh));
    Library.bumpRevision(s.id);
    lib.update(
      s.copyWith(pages: order.length).stamped([
        ScoreSection.document,
      ], DateTime.now()),
    );
  }

  /// Syncs the device in use with the folder, but for [leftOut].
  Future<SyncSession> sync({
    SyncOptions? options,
    List<LeftOut> leftOut = const [],
  }) => _run(folder(options), options ?? usual, leftOut);

  SyncPeer folder([SyncOptions? options]) => CloudPeer(
    drive,
    id: 'folder',
    name: 'Folder',
    options: () => options ?? usual,
  );

  /// Everything as the backup has it.
  static const asBackup = SyncOptions(direction: SyncDirection.toThis);

  /// Merges backup [file] into the device in use.
  Future<SyncSession> merge(File file, {SyncOptions options = asBackup}) =>
      _run(BackupPeer(file, label: 'Backup'), options);

  /// One of the app's own snapshots: no PDFs in it.
  Future<File> snapshot() async {
    await Backups.snapshot(Backups.beforeSync);
    return (await Backups.snapshots()).first.file;
  }

  Future<SyncSession> _run(
    SyncPeer peer,
    SyncOptions options, [
    List<LeftOut> leftOut = const [],
  ]) async {
    final s = SyncSession(peer, options);
    addTearDown(s.dispose);
    await s.prepare();
    expect(s.failure, isNull);
    if (leftOut.isNotEmpty) await s.setLeftOut(leftOut, out: true);
    await s.run(_Yes());
    expect(s.failure, isNull);
    return s;
  }
}

class _Yes implements SyncPrompter {
  @override
  Future<bool> confirm(SyncWarning w) async => true;
}
