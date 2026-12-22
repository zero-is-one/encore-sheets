import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';

import '../../../core/known_problem.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/db/docs_db.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../local/applier.dart';
import '../local/fingerprints.dart';
import '../local/library_snapshot.dart';
import '../local/score_sections.dart';
import '../local/stamp_sync.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';
import '../run/sync_peer.dart';

/// Why a backup can't be synced from.
enum BackupProblem { notBackup, noScores }

class BackupError implements Exception {
  const BackupError(this.problem);

  final BackupProblem problem;

  @override
  String toString() => 'BackupError: ${problem.name}';
}

/// A backup file (or one of this device's snapshots) as the other side of
/// a sync: read-only, so only this device changes. The zip is read as a
/// stream: its entries are listed first, and a file is unpacked only when
/// it's needed. Reading it happens in a background isolate.
class BackupPeer extends SyncPeer {
  BackupPeer(this.file, {required this.label});

  final File file;

  /// What the screen calls it (the file's name, or the snapshot's).
  final String label;

  InputFileStream? _input;
  Map<String, ArchiveFile>? _entries;

  /// Entry names by the hash of their content.
  final Map<String, String> _byHash = {};

  @override
  String get id => 'backup';

  @override
  String get name => label;

  @override
  bool get readOnly => true;

  @override
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress) async {
    await close();
    // This device's fingerprints of its scores' PDFs: a backup file of the
    // same size counts as the same file, without unpacking it.
    final prints = Fingerprints.load();
    final twins = <String, FileRef>{
      for (final s in Library.shared.scores)
        if (s.file case final f? when !f.startsWith('asset:'))
          s.uid: ?prints.cached(f),
    };
    final path = file.path;
    final r = await Isolate.run(() => _readBackup(path, twins));
    for (final name in r.skipped) {
      log(SyncEvent(SyncEventKind.skipped, name: name));
    }
    _byHash
      ..clear()
      ..addAll(r.byHash);
    progress(1, 1);
    return r.snapshot;
  }

  Map<String, ArchiveFile> _open() {
    if (_entries case final e?) return e;
    final input = InputFileStream(file.path);
    _input = input;
    return _entries = _entriesOf(ZipDecoder().decodeStream(input));
  }

  @override
  Future<void> fetch(FileRef ref, File dest) async {
    final name = _byHash[ref.hash];
    final f = name == null ? null : _open()[name];
    if (f == null) throw FileSystemException('Not in the backup', ref.hash);
    _unpack(f, dest);
  }

  @override
  Future<void> apply(
    SidePlan plan,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  ) async {}

  @override
  Future<void> close() async {
    await _input?.close();
    _input = null;
    _entries = null;
  }
}

Map<String, ArchiveFile> _entriesOf(Archive a) => {
  for (final f in a.files)
    if (f.isFile) f.name.replaceAll(r'\', '/'): f,
};

void _unpack(ArchiveFile f, File to) {
  final out = OutputFileStream(to.path);
  try {
    f.writeContent(out, freeMemory: true);
  } finally {
    out.closeSync();
  }
}

typedef _BackupRead = ({
  Snapshot snapshot,
  Map<String, String> byHash,
  List<String> skipped,
});

/// Runs in a background isolate: the backup at [path] as a snapshot.
/// [twins] are this device's PDF fingerprints by score uid.
Future<_BackupRead> _readBackup(String path, Map<String, FileRef> twins) async {
  final input = InputFileStream(path);
  // Files are unpacked here while they're read: the app may not be allowed
  // to write beside the backup.
  final scratch = await Directory.systemTemp.createTemp('encore-merge-');
  final libFile = File('${scratch.path}/library.db');
  DocsDb? db;
  try {
    final Map<String, ArchiveFile> entries;
    try {
      entries = _entriesOf(ZipDecoder().decodeStream(input));
    } on Object {
      throw const BackupError(BackupProblem.notBackup);
    }
    if (!entries.containsKey('backup.json')) {
      throw const BackupError(BackupProblem.notBackup);
    }
    final saved = entries[LibraryDb.fileName];
    if (saved == null) throw const BackupError(BackupProblem.noScores);
    _unpack(saved, libFile);
    if (LibraryDb.isNewer(libFile)) throw const BackupTooNew();
    final lib = await Library.readFrom(libFile, copy: true);
    db = DocsDb.open(libFile.path, readOnly: true);
    final docs = _ZipDocs(entries, db);
    if (lib.scores.isEmpty) throw const BackupError(BackupProblem.noScores);
    final byHash = <String, String>{};
    final tmp = File('${scratch.path}/file');
    Future<FileRef?> fingerprint(String rel) async {
      final f = entries[rel];
      if (f == null) return null;
      final ext = rel.contains('.') ? rel.split('.').last.toLowerCase() : '';
      final id = int.tryParse(RegExp(r'\d+').firstMatch(rel)?.group(0) ?? '');
      final uid = id == null ? null : lib.tryById(id)?.uid;
      final twin = uid == null ? null : twins[uid];
      if (twin != null && twin.size == f.size && rel.startsWith('scores/')) {
        byHash[twin.hash] = rel;
        return twin;
      }
      try {
        _unpack(f, tmp);
        final hash = await hashFile(tmp);
        byHash[hash] = rel;
        return FileRef(hash: hash, size: f.size, ext: ext);
      } on Object {
        docs.skipped.add(rel);
        return null;
      } finally {
        if (tmp.existsSync()) tmp.deleteSync();
      }
    }

    // The backup's own custom stamps name its annotations' stamps.
    final reader = SectionReader(
      docs,
      fingerprint,
      StampMapper(doc: docs.read('stamps') ?? const {}),
    );
    final snap = await snapshotOf(lib, reader);
    return (snapshot: snap, byHash: byHash, skipped: docs.skipped);
  } finally {
    db?.close();
    await input.close();
    try {
      await scratch.delete(recursive: true);
    } on FileSystemException {
      // A temporary folder: the system clears it.
    }
  }
}

/// A backup's documents: in its database ([db]) or files; a damaged one is
/// skipped (and listed).
class _ZipDocs implements DocSource {
  _ZipDocs(this.entries, this.db);

  final Map<String, ArchiveFile> entries;
  final DocsDb db;
  final List<String> skipped = [];

  @override
  Map<String, Object?>? read(String name) {
    if (!DocsDb.handles(name)) return _file(name);
    try {
      return db.read(name, DocsDb.hasFile(name) ? _file(name) : null);
    } on Object {
      skipped.add(name);
      return null;
    }
  }

  Map<String, Object?>? _file(String name) {
    final f = entries['$name.json'];
    if (f == null) return null;
    try {
      return (jsonDecode(utf8.decode(f.readBytes() ?? const [])) as Map).cast();
    } on Object {
      skipped.add('$name.json');
      return null;
    }
  }
}
