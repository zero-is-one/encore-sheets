import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/device_name.dart';
import '../../../core/models/item_uid.dart';
import '../../../core/models/score_section.dart';
import '../engine/snapshot_ops.dart';
import '../local/applier.dart';
import '../local/fingerprints.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_memory.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import '../run/sync_peer.dart';
import 'cloud_files.dart';
import 'cloud_folder.dart';
import 'cloud_import.dart';
import 'folder_imports.dart';
import 'sync_drive.dart';

/// Why a folder can't be synced with.
enum FolderProblem {
  /// It has files but no library: not a sync folder.
  notSyncFolder,

  /// A newer app version wrote it.
  newerVersion,
}

class FolderError implements Exception {
  const FolderError(this.problem);

  final FolderProblem problem;

  @override
  String toString() => 'FolderError: ${problem.name}';
}

/// A cloud folder as the other side of a sync (see [CloudFolder]).
class CloudPeer extends SyncPeer {
  CloudPeer(
    this.drive, {
    required this.id,
    required this.name,
    this.options = _defaults,
    this.importer = importFolderFile,
  });

  final SyncDrive drive;

  @override
  final String id;

  @override
  final String name;

  /// Look for files replaced by hand ([SyncDrive.seesAllFiles] only).
  bool get checkChanged => options().checkChanged;

  /// Make scores from files dropped into the folder (two-way only).
  bool get searchNew => options().searchNew;

  /// The sync's options, read when it runs (they may change meanwhile).
  final SyncOptions Function() options;

  static SyncOptions _defaults() => SyncRules.defaults(SyncMode.cloud);

  /// Imports a dropped file; returns the new score's uid.
  final Future<String?> Function(File file, String name) importer;

  Snapshot? _snap;
  FolderIndex _index = FolderIndex();
  String _rev = '';
  bool _new = false;

  /// How the library at [_rev] looks from outside, on a server whose revs
  /// aren't to be seen there ([_current]).
  (String, int, DateTime?)? _look;

  /// Files the library at [_lostAt] lists that weren't there when this
  /// device needed them.
  final _lost = <String>{};
  String _lostAt = '';

  /// Files replaced or deleted by hand were found: the folder's library
  /// still says what was there before.
  bool _outdated = false;

  @override
  bool get outdated => _outdated;

  /// The folder's last writes, oldest first ([CloudFolder.writes]).
  List<String> _writes = const [];

  /// The folder still comes from write [mark]. One put back to an older
  /// state, made anew, or written by an app that doesn't list its writes
  /// hasn't got it.
  @override
  bool follows(String mark) => _writes.contains(mark);

  @override
  Future<String?> remember(SyncMemory memory) async => _writes.lastOrNull;

  @override
  bool get hasTrash => false;

  @override
  bool get isFolder => true;

  @override
  bool get isNew => _new;

  @override
  bool get rereadForRun => searchNew && drive.seesAllFiles;

  @override
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress) async {
    _outdated = false;
    final made = await drive.prepare();
    final lib = await drive.read(CloudFolder.library);
    if (lib == null) {
      if (!made && !await _begun() && (await drive.listAll()).isNotEmpty) {
        throw const FolderError(FolderProblem.notSyncFolder);
      }
      _new = true;
      _rev = '';
      _index = FolderIndex();
      _writes = const [];
      return _snap = Snapshot();
    }
    _new = false;
    _rev = lib.rev;
    _look = null;
    // A large library takes a while to parse: off the screen's isolate.
    final bytes = lib.bytes;
    final parsed = await Isolate.run(() => _parseLibrary(bytes));
    var snap = parsed.snapshot;
    _index = parsed.index;
    _writes = parsed.writes;
    if (_lostAt != _rev) _lost.clear();
    _lost.forEach(_index.files.remove);
    final gone = await CloudFiles(
      drive,
      _index,
    ).settle(CloudFiles.wanted(snap));
    // Another device may just be giving them other names.
    if (gone && !await _current()) return snapshot(log, progress);
    // So that the next device doesn't look for them.
    if (gone || _lost.isNotEmpty) _outdated = true;
    if (checkChanged && drive.seesAllFiles) {
      snap = await _changedFiles(snap, log, progress);
    }
    snap = _withoutLost(snap);
    if (searchNew && running && drive.seesAllFiles) {
      await _newFiles(log, CloudFiles.wanted(snap).values);
    }
    progress(1, 1);
    return _snap = snap;
  }

  /// Whether the folder's library is still the one last read or written
  /// here.
  Future<bool> _current() async {
    final now = await drive.stat(CloudFolder.library);
    if (now == null) return false;
    final look = (now.rev, now.size, now.modified);
    if (look == _look || now.rev.isNotEmpty && now.rev == _rev) return true;
    if ((await drive.read(CloudFolder.library))?.rev != _rev) return false;
    _look = look;
    return true;
  }

  /// Whether a first sync began here and stopped before the library was
  /// written: the folder has its manifest.
  Future<bool> _begun() async {
    final file = await drive.read(CloudFolder.manifest);
    if (file == null) return false;
    final Object? j;
    try {
      j = jsonDecode(utf8.decode(file.bytes));
    } on FormatException {
      return false;
    }
    if (j is! Map || j['format'] != CloudFolder.format) return false;
    if ((j['version'] as int? ?? 0) > Snapshot.version) {
      throw const FolderError(FolderProblem.newerVersion);
    }
    return true;
  }

  /// [snap] with the files the folder hasn't got taken out of its scores
  /// and papers: that side is missing them, so a device that has them sends
  /// them again, and none waits for one that can't come.
  Snapshot _withoutLost(Snapshot snap) {
    bool lost(Object? data, String key) {
      final ref = FileRef.inData(data, key);
      return ref != null && !_index.files.containsKey(ref.hash);
    }

    for (final s in [...snap.scores.values]) {
      final parts = {...s.sections};
      for (final (section, key) in const [
        (ScoreSection.document, 'pdf'),
        (ScoreSection.audio, 'file'),
      ]) {
        final v = parts[section];
        if (v == null || !lost(v.data, key)) continue;
        parts[section] = SectionValue(
          at: v.at,
          data: {...(v.data! as Map).cast<String, Object?>()}..remove(key),
        );
        snap.scores[s.uid] = s.copyWith(sections: parts);
      }
    }
    for (final p in [...snap.papers.values]) {
      if (!lost(p.data, 'pdf')) continue;
      snap.papers[p.uid] = SideGroup(
        uid: p.uid,
        name: p.name,
        at: p.at,
        data: {...p.data}..remove('pdf'),
      );
    }
    return snap;
  }

  /// Files replaced by hand: re-read and fingerprinted, so the library
  /// sees the new ones (as changed now).
  Future<Snapshot> _changedFiles(
    Snapshot snap,
    SyncLog log,
    SyncProgress progress,
  ) async {
    final entries = [..._index.files.entries];
    final swap = <String, FileRef>{};
    for (final (i, e) in entries.indexed) {
      progress(i, entries.length);
      final now = await drive.stat(e.value.path);
      if (now == null) {
        // Gone from the folder: sent again by a device that has it.
        _index.files.remove(e.key);
        _outdated = true;
        continue;
      }
      if (now.rev.isEmpty || now.rev == e.value.rev) continue;
      final ref = await _fingerprint(e.value.path, now);
      _outdated = true;
      _index.files.remove(e.key);
      _index.files[ref.hash] = IndexEntry(
        path: e.value.path,
        size: now.size,
        rev: now.rev,
        modified: now.modified,
        // The user's own file still stays where it is.
        source: e.value.source,
      );
      if (ref.hash != e.key) swap[e.key] = ref;
    }
    if (swap.isEmpty) return snap;
    final at = DateTime.now().toUtc();
    for (final s in [...snap.scores.values]) {
      final parts = {...s.sections};
      var changed = false;
      for (final MapEntry(key: section, value: v) in s.sections.entries) {
        final d = v.data;
        if (d is! Map) continue;
        for (final key in const ['pdf', 'file']) {
          final old = FileRef.inData(d, key);
          final repl = old == null ? null : swap[old.hash];
          if (repl == null) continue;
          parts[section] = SectionValue(
            at: at,
            data: {...d.cast<String, Object?>(), key: repl.toJson()},
          );
          changed = true;
        }
      }
      if (changed) snap.scores[s.uid] = s.copyWith(sections: parts);
    }
    for (final p in [...snap.papers.values]) {
      final repl = swap[p.pdf?.hash];
      if (repl == null) continue;
      snap.papers[p.uid] = SideGroup(
        uid: p.uid,
        name: p.name,
        at: at,
        data: {...p.data, 'pdf': repl.toJson()},
      );
    }
    return snap;
  }

  Future<FileRef> _fingerprint(String path, DriveItem item) async {
    final tmp = File(
      '${Directory.systemTemp.path}/encore-sync-${item.rev.hashCode}',
    );
    try {
      await drive.download(path, tmp);
      final hash = await hashFile(tmp);
      final ext = path.contains('.') ? path.split('.').last.toLowerCase() : '';
      return FileRef(hash: hash, size: tmp.lengthSync(), ext: ext);
    } finally {
      if (tmp.existsSync()) tmp.deleteSync();
    }
  }

  /// Files dropped into the folder by hand become scores here; they stay
  /// where they are in the folder. A copy of a file it has already isn't
  /// another score.
  Future<void> _newFiles(SyncLog log, Iterable<String> wanted) async {
    final known = {for (final e in _index.files.values) e.path, ...wanted};
    for (final item in await drive.listAll()) {
      if (CloudFolder.own.contains(item.path) ||
          known.contains(item.path) ||
          CloudFolder.isBeside(item.path) ||
          CloudFolder.isNamed(item.path) ||
          !importableInFolder(item.name)) {
        continue;
      }
      final tmp = File(
        '${Directory.systemTemp.path}/encore-new-${item.path.hashCode}',
      );
      try {
        await drive.download(item.path, tmp);
        final hash = await hashFile(tmp);
        final had = _index.files[hash];
        if (had != null && await drive.stat(had.path) != null) continue;
        // Moved by hand, or imported by a sync that stopped before the folder's index was
        // saved: not again.
        if (had == null && !FolderImports.has(id, hash)) {
          final uid = await importer(tmp, item.name);
          if (uid == null) continue;
          FolderImports.add(id, hash, uid);
        }
        _index.files[hash] = IndexEntry(
          path: item.path,
          size: item.size,
          rev: item.rev,
          modified: item.modified,
          source: had?.source ?? true,
        );
        if (had == null) {
          log(SyncEvent(SyncEventKind.imported, name: item.name));
        }
      } finally {
        if (tmp.existsSync()) tmp.deleteSync();
      }
    }
  }

  @override
  Future<void> fetch(FileRef ref, File dest) async {
    final entry = _index.files[ref.hash];
    if (entry == null) {
      throw DriveError(DriveProblem.status, detail: 'missing ${ref.hash}');
    }
    try {
      await drive.download(entry.path, dest);
    } on Object {
      if (!await _isGone(entry.path)) rethrow;
      // Another device may have given it its name since.
      final files = CloudFiles(drive, _index);
      await files.settle(CloudFiles.wanted(_snap!));
      final now = _index.files[ref.hash]?.path;
      if (now != null && now != entry.path) {
        await drive.download(now, dest);
        return;
      }
      // Read again without it, and without any other that's missing.
      _lost.addAll([ref.hash, ...await files.missing()]);
      _lostAt = _rev;
      throw const SyncConflict();
    }
  }

  Future<bool> _isGone(String path) async {
    try {
      return await drive.stat(path) == null;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> apply(
    SidePlan plan,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  ) async {
    final old = _snap ?? Snapshot();
    final snap = old.copy();
    applyToSnapshot(snap, plan);
    final want = CloudFiles.wanted(snap);
    final files = CloudFiles(drive, _index);
    // Before any file, so that a folder this sync stops in is still known
    // as one.
    if (_new) await _writeManifest();
    await files.send(
      want,
      {...CloudFiles.wanted(old).keys},
      local,
      log,
      (done, total) => progress(4 * done, 5 * total),
    );
    await _writeLibrary(snap);
    FolderImports.saved(id);
    // Only now: until the library was written, the folder's old one still
    // led to these files.
    if (!await files.tidy(
      want,
      _current,
      (done, total) => progress(4 * total + done, 5 * total),
    )) {
      return;
    }
    try {
      await _writeLibrary(snap, again: true);
    } on Object {
      // The sync is done; the next one finds the moved files.
    }
  }

  /// Writes [snap] and the index. [again]: only the index changed since the
  /// last time, so it isn't another write of the library.
  Future<void> _writeLibrary(Snapshot snap, {bool again = false}) async {
    final writes = again
        ? _writes
        : [
            ..._writes.skip(
              max(0, _writes.length - CloudFolder.keepWrites + 1),
            ),
            newUid(),
          ];
    final body = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': CloudFolder.format,
          'version': Snapshot.version,
          'library': snap.toJson(),
          'index': _index.toJson(),
          CloudFolder.writes: writes,
        }),
      ),
    );
    try {
      _rev = await drive.write(CloudFolder.library, body, ifRev: _rev);
    } on DriveConflict {
      throw const SyncConflict();
    }
    _look = null;
    _writes = writes;
    _outdated = false;
    if (again) return;
    try {
      await _writeManifest();
    } on Object {
      // Only informative once there's a library.
    }
  }

  Future<void> _writeManifest() => drive.write(
    CloudFolder.manifest,
    Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': CloudFolder.format,
          'version': Snapshot.version,
          'device': DeviceName.current,
          'at': DateTime.now().toUtc().toIso8601String(),
        }),
      ),
    ),
  );
}

/// The folder's `library.json`: its library and file index. Throws a
/// [FolderError] when it isn't one this app can read.
({Snapshot snapshot, FolderIndex index, List<String> writes}) _parseLibrary(
  Uint8List bytes,
) {
  final j = (jsonDecode(utf8.decode(bytes)) as Map).cast<String, Object?>();
  if (j['format'] != CloudFolder.format) {
    throw const FolderError(FolderProblem.notSyncFolder);
  }
  if ((j['version'] as int? ?? 0) > Snapshot.version) {
    throw const FolderError(FolderProblem.newerVersion);
  }
  return (
    snapshot: Snapshot.fromJson(((j['library'] as Map?) ?? const {}).cast()),
    index: FolderIndex.fromJson(((j['index'] as Map?) ?? const {}).cast()),
    writes: [
      ...((j[CloudFolder.writes] as List?) ?? const []).whereType<String>(),
    ],
  );
}
