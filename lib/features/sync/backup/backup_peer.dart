import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';

import '../../../core/library/library.dart';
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
/// it's needed.
class BackupPeer extends SyncPeer {
  BackupPeer(this.file, {required this.label});

  final File file;

  /// What the screen calls it (the file's name, or the snapshot's).
  final String label;

  InputFileStream? _input;
  Map<String, ArchiveFile> _entries = const {};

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
    final input = InputFileStream(file.path);
    _input = input;
    final Archive archive;
    try {
      archive = ZipDecoder().decodeStream(input);
    } on Object {
      throw const BackupError(BackupProblem.notBackup);
    }
    _entries = {
      for (final f in archive.files)
        if (f.isFile) f.name.replaceAll(r'\', '/'): f,
    };
    if (!_entries.containsKey('backup.json')) {
      throw const BackupError(BackupProblem.notBackup);
    }
    final libJson = _doc('library', log);
    if (libJson == null) throw const BackupError(BackupProblem.noScores);
    final lib = Library.fromJson(libJson);
    if (lib.scores.isEmpty) throw const BackupError(BackupProblem.noScores);
    final docs = _ZipDocs(this, log);
    // The backup's own custom stamps name its annotations' stamps.
    final reader = SectionReader(
      docs,
      (rel) => _fingerprint(rel, lib),
      StampMapper(doc: docs.read('stamps') ?? const {}),
    );
    return snapshotOf(lib, reader, onScore: progress);
  }

  /// Document [name] from the backup; null when missing or damaged (a
  /// damaged one is logged and skipped).
  Map<String, Object?>? _doc(String name, SyncLog log) {
    final f = _entries['$name.json'];
    if (f == null) return null;
    try {
      return (jsonDecode(utf8.decode(f.readBytes() ?? const [])) as Map).cast();
    } on Object {
      log(SyncEvent(SyncEventKind.skipped, name: '$name.json'));
      return null;
    }
  }

  /// The fingerprint of backup file [rel]. A score this device has with a
  /// file of the same size counts as the same file (no unpacking).
  Future<FileRef?> _fingerprint(String rel, Library lib) async {
    final f = _entries[rel];
    if (f == null) return null;
    final ext = rel.contains('.') ? rel.split('.').last.toLowerCase() : '';
    final local = _localTwin(rel, lib);
    if (local != null && local.size == f.size) {
      _byHash[local.hash] = rel;
      return local;
    }
    final tmp = File(
      '${file.parent.path}${Platform.pathSeparator}.encore-hash.tmp',
    );
    try {
      _write(f, tmp);
      final hash = await hashFile(tmp);
      _byHash[hash] = rel;
      return FileRef(hash: hash, size: f.size, ext: ext);
    } on Object {
      return null;
    } finally {
      if (tmp.existsSync()) tmp.deleteSync();
    }
  }

  /// This device's fingerprint of the file the same score uses here.
  FileRef? _localTwin(String rel, Library backup) {
    final id = int.tryParse(RegExp(r'\d+').firstMatch(rel)?.group(0) ?? '');
    final uid = id == null ? null : backup.tryById(id)?.uid;
    final here = uid == null ? null : Library.shared.scoreByUid(uid);
    final file = here?.file;
    if (file == null || file.startsWith('asset:')) return null;
    final known = _localPrints ??= Fingerprints.load();
    return known.cached(file);
  }

  Fingerprints? _localPrints;

  void _write(ArchiveFile f, File to) {
    final out = OutputFileStream(to.path);
    try {
      f.writeContent(out, freeMemory: true);
    } finally {
      out.closeSync();
    }
  }

  @override
  Future<void> fetch(FileRef ref, File dest) async {
    final name = _byHash[ref.hash];
    final f = name == null ? null : _entries[name];
    if (f == null) throw FileSystemException('Not in the backup', ref.hash);
    _write(f, dest);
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
  }
}

class _ZipDocs implements DocSource {
  _ZipDocs(this.peer, this.log);

  final BackupPeer peer;
  final SyncLog log;

  @override
  Map<String, Object?>? read(String name) => peer._doc(name, log);
}
