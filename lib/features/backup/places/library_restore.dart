import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/known_problem.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/pending_files.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../reader/settings/prefs_store.dart';
import '../../sync/cloud/sync_drive.dart';
import '../../sync/local/fingerprints.dart';
import 'backup_folder.dart';
import 'backup_places.dart';
import 'backup_upload.dart';
import 'library_pack.dart';

/// The backup was made by a newer version of the app.
class BackupTooNew implements KnownProblem {
  const BackupTooNew();
}

/// A file of the backup isn't in the place any more, or isn't what
/// the backup says.
class BackupFileLost implements KnownProblem {
  const BackupFileLost(this.path);

  final String path;

  @override
  String toString() => 'BackupFileLost: $path';
}

/// Restores a backup from a place in two steps. [start] brings back the library
/// itself (titles, setlists, marks, settings), which is small, and swaps
/// it in. The PDFs and recordings then download one by one while the
/// library is used ([PendingFiles]); what's left is kept in
/// `backup-restore.json` beside the library folder, so it goes on after a
/// restart ([resume]).
class LibraryRestore extends ChangeNotifier {
  LibraryRestore({this.places});

  static LibraryRestore shared = LibraryRestore();

  final BackupPlaces? places;
  BackupPlaces get _backup => places ?? BackupPlaces.shared;

  bool _starting = false;
  bool _downloading = false;
  Object? _error;
  BackupWhere? _from;
  List<BackupFile> _left = [];
  int _totalFiles = 0;
  int _totalBytes = 0;
  final _failed = <BackupFile>[];

  /// The library itself is being brought back and swapped in.
  bool get starting => _starting;

  /// Where the files come from; null when none are to come.
  BackupWhere? get from => active ? _from : null;

  /// Files are still to come.
  bool get active => _left.isNotEmpty;
  bool get downloading => _downloading;

  /// Why downloading stopped; null while it goes on.
  Object? get error => _error;

  int get totalFiles => _totalFiles;
  int get doneFiles => _totalFiles - _left.length - lost;
  int get totalBytes => _totalBytes;
  int get doneBytes =>
      _totalBytes - _left.followedBy(_failed).fold(0, (sum, f) => sum + f.size);
  double get progress => _totalBytes == 0
      ? (_totalFiles == 0 ? 1 : doneFiles / _totalFiles)
      : doneBytes / _totalBytes;

  /// Files that were no longer in the place.
  int get lost => _failed.length;
  bool get incomplete => !active && lost > 0;
  String get firstMissing => _failed.first.path;

  void dismissLoss() {
    if (!incomplete) return;
    _forget();
    _saveLeft();
    notifyListeners();
  }

  Future<void> retryMissing() async {
    if (!incomplete || _starting) return;
    _left = [..._failed];
    _failed.clear();
    PendingFiles.shared.replace([for (final f in _left) f.path]);
    await _download();
  }

  static Directory get _beside => AppStorage.root!.parent;
  static File get _file =>
      File('${_beside.path}${Platform.pathSeparator}backup-restore.json');

  /// Files that come after the library is open.
  static bool _later(String path) =>
      path.toLowerCase().endsWith('.pdf') || isAudioFile(path);

  /// A path from a backup that stays inside the library folder.
  static bool _safe(String path) =>
      path.isNotEmpty &&
      !path.startsWith('/') &&
      !path.contains(r'\') &&
      !path.contains(':') &&
      !path.split('/').contains('..');

  /// Puts [info]'s library in place of this one (a snapshot of it is kept
  /// first) and begins downloading its files. App settings and pedal and
  /// MIDI bindings come back when [settings] and [bindings] say so and it
  /// holds them. Reload what's read from storage afterwards
  /// (`reloadAfterRestore`).
  Future<void> start(
    BackupWhere where,
    BackupCopy info, {
    bool settings = true,
    bool bindings = true,
  }) async {
    if (_starting) return;
    if (info.tooNew) throw const BackupTooNew();
    _starting = true;
    _stopDownloading();
    notifyListeners();
    try {
      await _backup.hold(() => _start(where, info, settings, bindings));
    } finally {
      _starting = false;
      notifyListeners();
      unawaited(_download());
    }
  }

  Future<void> _start(
    BackupWhere where,
    BackupCopy info,
    bool withSettings,
    bool withBindings,
  ) async {
    final staging = Directory(
      '${_beside.path}${Platform.pathSeparator}backup-restore',
    );
    try {
      final files = [
        for (final f in info.files)
          if (_safe(f.path)) f,
      ];
      final folder = await _backup.openFolder(where);
      if (staging.existsSync()) staging.deleteSync(recursive: true);
      staging.createSync(recursive: true);
      final first = <String, String>{};
      for (final (i, f) in files.where((f) => !_later(f.path)).indexed) {
        final to = File('${staging.path}${Platform.pathSeparator}$i');
        await fetch(folder.drive, f, to);
        if (f.path == LibraryPack.path) {
          final db = File('${to.path}.db');
          await LibraryPack.unpack(to, db);
          first[LibraryDb.fileName] = db.path;
        } else {
          first[f.path] = to.path;
        }
      }

      // What's here already, unchanged, isn't downloaded again.
      // Replacements can preserve both file size and modification time.
      final later = [
        for (final f in files)
          if (_later(f.path)) f,
      ];
      final here = <String>{};
      for (final f in later) {
        final local = AppStorage.file(f.path);
        if (local.existsSync() && local.lengthSync() == f.size) {
          try {
            if (await hashFile(local) == f.hash) here.add(f.path);
          } on FileSystemException {
            // An unreadable local copy cannot be reused.
          }
        }
      }
      final left = [
        for (final f in later)
          if (!here.contains(f.path)) f,
      ];

      final zip = File('${staging.path}${Platform.pathSeparator}library.zip');
      final settings = withSettings && info.parts.contains(BackupPart.settings);
      final bindings = withBindings && info.parts.contains(BackupPart.bindings);
      await Backups.pack(zip, first, settings: settings, bindings: bindings);
      await Backups.restoreFile(
        zip,
        settings: settings,
        bindings: bindings,
        keep: (p) => here.contains(p) || (!info.audio && isAudioFile(p)),
      );
      _clearOthers(here);
      // Before anything saves: what's in memory is the replaced library's
      // (on a new device, the defaults).
      PrefsStore.load();
      CloudAccounts.shared.mergeRestored();
      // A new device goes on backing up where its library came from.
      if (where.kind == PlaceKind.cloud && !_backup.places.any((p) => p.away)) {
        _backup.add(where);
      }

      _from = where;
      _left = left;
      _totalFiles = later.length;
      _totalBytes = later.fold(0, (sum, f) => sum + f.size);
      _failed.clear();
      _error = null;
      _saveLeft();
      PendingFiles.shared.replace([for (final f in left) f.path]);
      Library.invalidateFiles();
    } finally {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
    }
  }

  /// Deletes the replaced library's PDFs: a score of the restored one may
  /// have the same file name, and would show the other's music.
  static void _clearOthers(Set<String> keep) {
    final root = AppStorage.root!;
    for (final e in root.listSync(recursive: true)) {
      if (e is! File || !e.path.toLowerCase().endsWith('.pdf')) continue;
      final rel = e.path
          .substring(root.path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (!keep.contains(rel)) e.deleteSync();
    }
  }

  /// Downloads [f] to [to] and checks it's what the backup says.
  static Future<void> fetch(SyncDrive drive, BackupFile f, File to) async {
    final at = BackupFolder.fileAt(f.hash);
    try {
      await drive.download(at, to);
    } on Object {
      if (await drive.stat(at) == null) throw BackupFileLost(f.path);
      rethrow;
    }
    if (await hashFile(to) != f.hash) throw BackupFileLost(f.path);
  }

  void _saveLeft() {
    if (_left.isEmpty && _failed.isEmpty) {
      if (_file.existsSync()) _file.deleteSync();
      return;
    }
    _file.writeAsStringSync(
      jsonEncode({
        'from': whereToJson(_from!),
        'files': _totalFiles,
        'bytes': _totalBytes,
        'left': [
          for (final f in _left.followedBy(_failed))
            {'p': f.path, 'h': f.hash, 's': f.size},
        ],
      }),
      flush: true,
    );
  }

  /// Reads what a restore before the app closed still had to download.
  void load() {
    if (AppStorage.root == null || !_file.existsSync()) return;
    try {
      final j = (jsonDecode(_file.readAsStringSync()) as Map)
          .cast<String, Object?>();
      _failed.clear();
      _from = whereFromJson(j['from']);
      _totalFiles = j['files']! as int;
      _totalBytes = j['bytes']! as int;
      _left = [
        for (final f in (j['left']! as List).cast<Map<Object?, Object?>>())
          if (_safe(f['p']! as String) &&
              !AppStorage.file(f['p']! as String).existsSync())
            (
              path: f['p']! as String,
              hash: f['h']! as String,
              size: f['s']! as int,
            ),
      ];
      PendingFiles.shared.replace([for (final f in _left) f.path]);
      if (_left.isEmpty) _saveLeft();
    } on Object catch (e) {
      debugPrint('Could not read backup-restore.json: $e');
    }
  }

  /// Runs [replace], which puts another library in place of this one: the
  /// files still to come were this one's, so they no longer are. They go on
  /// coming if it fails.
  Future<void> replacedBy(Future<void> Function() replace) async {
    _stopDownloading();
    notifyListeners();
    try {
      await replace();
    } on Object {
      unawaited(_download());
      rethrow;
    }
    _forget();
    if (AppStorage.root != null) _saveLeft();
    notifyListeners();
  }

  void _forget() {
    _left = [];
    _error = null;
    _from = null;
    _totalFiles = _totalBytes = 0;
    _failed.clear();
    PendingFiles.shared.replace(const []);
  }

  Timer? _retry;

  /// Goes on downloading, now or after a failure.
  Future<void> resume() => _download();

  /// Raised when a running download should stop (a new restore began).
  int _turn = 0;
  void _stopDownloading() {
    _turn++;
    _retry?.cancel();
    _downloading = false;
  }

  Future<void> _download() async {
    if (_downloading || _starting || _left.isEmpty) return;
    final from = _from;
    final turn = ++_turn;
    _retry?.cancel();
    _downloading = true;
    _error = null;
    notifyListeners();
    try {
      if (from == null) throw const DriveError(DriveProblem.auth);
      final drive = await _backup.openDrive(from);
      await drive.prepare();
      while (_left.isNotEmpty && turn == _turn) {
        // The score the user opened comes first.
        final wanted = PendingFiles.shared.wanted;
        final f = _left.firstWhere(
          (f) => f.path == wanted,
          orElse: () => _left.first,
        );
        final target = AppStorage.file(f.path);
        final part = File('${target.path}.tmp');
        try {
          await target.parent.create(recursive: true);
          await fetch(drive, f, part);
          if (turn != _turn) return;
          if (!target.existsSync()) await part.rename(target.path);
        } on BackupFileLost catch (e) {
          debugPrint('$e');
          if (turn != _turn) return;
          _failed.add(f);
        } finally {
          if (turn == _turn && part.existsSync()) part.deleteSync();
        }
        if (turn != _turn) return;
        _left = [
          for (final l in _left)
            if (l.path != f.path) l,
        ];
        _saveLeft();
        if (target.existsSync()) ArrivingScores.arrived(f.path);
        PendingFiles.shared.done(f.path);
        notifyListeners();
      }
    } on Object catch (e) {
      if (turn != _turn) return;
      debugPrint('The restore stopped: $e');
      _error = e;
      // Signing in again, or Try again, resumes it sooner.
      _retry = Timer(const Duration(minutes: 2), () => unawaited(_download()));
    } finally {
      if (turn == _turn) {
        _downloading = false;
        notifyListeners();
      }
    }
  }

  /// Forgets everything (tests).
  @visibleForTesting
  void reset() {
    _stopDownloading();
    _starting = false;
    _forget();
  }
}
