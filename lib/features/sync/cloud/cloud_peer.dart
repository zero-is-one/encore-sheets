import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/device_name.dart';
import '../../../core/models/item_uid.dart';
import '../engine/snapshot_ops.dart';
import '../local/applier.dart';
import '../local/fingerprints.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_memory.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import '../run/sync_peer.dart';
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
  bool get isNew => _new;

  @override
  bool get rereadForRun => searchNew && drive.seesAllFiles;

  @override
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress) async {
    final made = await drive.prepare();
    final lib = await drive.read(CloudFolder.library);
    if (lib == null) {
      if (!made && (await drive.listAll()).isNotEmpty) {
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
    // A large library takes a while to parse: off the screen's isolate.
    final bytes = lib.bytes;
    final parsed = await Isolate.run(() => _parseLibrary(bytes));
    var snap = parsed.snapshot;
    _index = parsed.index;
    _writes = parsed.writes;
    if (checkChanged && drive.seesAllFiles) {
      snap = await _changedFiles(snap, log, progress);
    }
    if (searchNew && running && drive.seesAllFiles) {
      await _newFiles(log);
    }
    progress(1, 1);
    return _snap = snap;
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
        continue;
      }
      if (now.rev.isEmpty || now.rev == e.value.rev) continue;
      final ref = await _fingerprint(e.value.path, now);
      _index.files.remove(e.key);
      _index.files[ref.hash] = IndexEntry(
        path: e.value.path,
        size: now.size,
        rev: now.rev,
        modified: now.modified,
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
  /// where they are in the folder.
  Future<void> _newFiles(SyncLog log) async {
    final known = {for (final e in _index.files.values) e.path};
    for (final item in await drive.listAll()) {
      if (CloudFolder.own.contains(item.path) ||
          known.contains(item.path) ||
          !importableInFolder(item.name)) {
        continue;
      }
      final tmp = File(
        '${Directory.systemTemp.path}/encore-new-${item.path.hashCode}',
      );
      try {
        await drive.download(item.path, tmp);
        final hash = await hashFile(tmp);
        // Imported by a sync that stopped before the folder's index was
        // saved: not again.
        if (!FolderImports.has(id, hash)) {
          final uid = await importer(tmp, item.name);
          if (uid == null) continue;
          FolderImports.add(id, hash, uid);
        }
        _index.files[hash] = IndexEntry(
          path: item.path,
          size: item.size,
          rev: item.rev,
          modified: item.modified,
          source: true,
        );
        log(SyncEvent(SyncEventKind.imported, name: item.name));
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
    await drive.download(entry.path, dest);
  }

  @override
  Future<void> apply(
    SidePlan plan,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  ) async {
    final snap = (_snap ?? Snapshot()).copy();
    applyToSnapshot(snap, plan);
    final want = <String, String>{};
    for (final s in snap.scores.values) {
      if (s.pdf case final f?) {
        want.putIfAbsent(
          f.hash,
          () => CloudFolder.pathFor('scores', s.title, s.uid, f.ext),
        );
      }
      if (s.audio case final f?) {
        want.putIfAbsent(
          f.hash,
          () => CloudFolder.pathFor('audio', s.title, s.uid, f.ext),
        );
      }
    }
    for (final p in snap.papers.values) {
      if (p.pdf case final f?) {
        want.putIfAbsent(
          f.hash,
          () => CloudFolder.pathFor('papers', p.name, p.uid, f.ext),
        );
      }
    }
    final upload = [
      for (final e in want.entries)
        if (!_index.files.containsKey(e.key)) e,
    ];
    for (final (i, e) in upload.indexed) {
      final file = local(e.key);
      if (file == null) continue;
      log(
        SyncEvent(
          SyncEventKind.sending,
          index: i + 1,
          count: upload.length,
          name: e.value.split('/').last,
        ),
      );
      final rev = await drive.upload(e.value, file);
      _index.files[e.key] = IndexEntry(
        path: e.value,
        size: file.lengthSync(),
        rev: rev,
        modified: DateTime.now(),
      );
      progress(i + 1, upload.length);
    }
    // Renamed scores' files follow their names.
    for (final e in want.entries) {
      final entry = _index.files[e.key];
      if (entry == null || entry.source || entry.path == e.value) continue;
      try {
        await drive.move(entry.path, e.value);
        _index.files[e.key] = IndexEntry(
          path: e.value,
          size: entry.size,
          rev: entry.rev,
          modified: entry.modified,
        );
      } on Object {
        // Keeps its old name.
      }
    }
    // Files nothing uses any more.
    for (final e in [..._index.files.entries]) {
      if (want.containsKey(e.key) || e.value.source) continue;
      _index.files.remove(e.key);
      // A changed file went up over the old one: the path is in use still.
      if (_index.files.values.any((f) => f.path == e.value.path)) continue;
      try {
        await drive.delete(e.value.path);
      } on Object {
        // Already gone.
      }
    }
    await _writeLibrary(snap);
    FolderImports.saved(id);
  }

  Future<void> _writeLibrary(Snapshot snap) async {
    final writes = [
      ..._writes.skip(max(0, _writes.length - CloudFolder.keepWrites + 1)),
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
    _writes = writes;
    final manifest = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': CloudFolder.format,
          'version': Snapshot.version,
          'device': DeviceName.current,
          'at': DateTime.now().toUtc().toIso8601String(),
        }),
      ),
    );
    try {
      await drive.write(CloudFolder.manifest, manifest);
    } on Object {
      // Only informative.
    }
  }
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
