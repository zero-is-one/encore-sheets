import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/device_id.dart';
import '../../../core/known_problem.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/pending_files.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../reader/annotation/stamps/custom_stamps.dart';
import '../../reader/settings/prefs_store.dart';
import '../../sync/cloud/sync_drive.dart';
import '../../sync/local/fingerprints.dart';
import 'backup_folder.dart';
import 'backup_places.dart';
import 'backup_upload.dart';
import 'library_pack.dart';
import 'restore_list.dart';
import 'restore_swap.dart';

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
///
/// The list is written before anything here is replaced, naming the
/// restore, and [RestoreSwap] tells whether its library made it: closed at
/// any point, the app finds the old library whole, or finishes.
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

  /// PDFs of the replaced library still to be deleted, once closed.
  List<StaleFile> _stale = [];

  int _spared = 0;

  /// How many PDFs the last restore left as they are here, since the backup
  /// lacks them (they couldn't be read when it was made).
  int get spared => _spared;

  /// Files that took another name, since one of [_stale] has theirs.
  Map<String, String> _renamed = {};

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

  /// Files that come after the library is open.
  static bool _later(String path) =>
      path.toLowerCase().endsWith('.pdf') || isAudioFile(path);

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
    _spared = 0;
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
          if (RestoreList.safe(f.path)) f,
      ];
      final folder = await _backup.openFolder(where);
      if (staging.existsSync()) staging.deleteSync(recursive: true);
      staging.createSync(recursive: true);
      final token = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
      final marker = File('${staging.path}${Platform.pathSeparator}token')
        ..writeAsStringSync(token);
      final got = <String, String>{};
      for (final (i, f) in files.where((f) => !_later(f.path)).indexed) {
        final to = File('${staging.path}${Platform.pathSeparator}$i');
        await fetch(folder.drive, f, to);
        if (f.path == LibraryPack.path) {
          final db = File('${to.path}.db');
          await LibraryPack.unpack(to, db);
          got[LibraryDb.fileName] = db.path;
        } else {
          got[f.path] = to.path;
        }
      }
      // Moved in in this order: see [RestoreSwap.done].
      final first = {
        LibraryDb.fileName: ?got.remove(LibraryDb.fileName),
        RestoreSwap.marker: marker.path,
        ...got,
      };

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
      final list = RestoreList(
        from: where,
        files: later.length,
        bytes: later.fold(0, (sum, f) => sum + f.size),
        left: left,
      );
      // PDFs this device's own backup couldn't read, and whose they are.
      final listed = {for (final f in files) f.path};
      final spare = {
        if (info.deviceId == DeviceId.current)
          for (final e in RestoreSwap.owners().entries)
            if (!listed.contains(e.key)) e.key: e.value,
      };
      final before = RestoreList.read();
      RestoreList.write({
        ...list.toJson(),
        'swapping': token,
        'keep': [...here],
        if (spare.isNotEmpty) 'spare': spare,
        'was': ?before,
      });
      try {
        await CloudAccounts.shared.through(
          () => Backups.restoreFile(
            zip,
            settings: settings,
            bindings: bindings,
            keep: (p) => here.contains(p) || (!info.audio && isAudioFile(p)),
            // Before anything saves: what's in memory is the replaced
            // library's (on a new device, the defaults). Stamps first: the
            // preferences only keep favorites there are.
            replaced: () {
              CustomStamps.shared.reload();
              PrefsStore.load();
            },
          ),
        );
      } on Object {
        if (RestoreSwap.done(token)) {
          _unfinished(left);
        } else {
          RestoreList.write(before);
        }
        rethrow;
      }
      try {
        _finishSwap(list, token, here, spare);
        await AppStorage.flush();
      } on Object {
        _unfinished(left);
        rethrow;
      }
      // A new device goes on backing up where its library came from.
      if (where.kind == PlaceKind.cloud && !_backup.places.any((p) => p.away)) {
        _backup.add(where);
      }
      Library.invalidateFiles();
    } finally {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
    }
  }

  /// The restored library is in place, but not everything after it was
  /// done: the next launch does. No backup is made until then.
  void _unfinished(List<BackupFile> left) {
    _forget();
    _stale = [];
    PendingFiles.shared.replace([
      RestoreSwap.marker,
      for (final f in left) f.path,
    ]);
  }

  /// The library of [list], restored as [token], is in place: takes out the
  /// replaced one's PDFs, all but [keep] and those of [spare] that are still
  /// the same score's, and waits for its own.
  void _finishSwap(
    RestoreList list,
    String token,
    Set<String> keep,
    Map<String, String> spare,
  ) {
    final spared = RestoreSwap.stillOwned(spare);
    _spared = spared.length;
    final stale = RestoreSwap.clearOthers({...keep, ...spared});
    final renamed = RestoreSwap.renames(stale, token);
    _take(
      RestoreList(
        from: list.from,
        files: list.files,
        bytes: list.bytes,
        left: [
          for (final f in list.left)
            (path: renamed[f.path] ?? f.path, hash: f.hash, size: f.size),
        ],
        stale: stale,
        renamed: renamed,
      ),
    );
    _saveLeft();
    RestoreSwap.rename(renamed);
    RestoreSwap.removeMarker();
    PendingFiles.shared.replace([for (final f in _left) f.path]);
  }

  void _take(RestoreList list) {
    _from = list.from;
    _left = list.left;
    _totalFiles = list.files;
    _totalBytes = list.bytes;
    _failed.clear();
    _error = null;
    _stale = list.stale;
    _renamed = list.renamed;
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

  void _saveLeft() => RestoreList.write(
    _left.isEmpty && _failed.isEmpty && _stale.isEmpty
        ? null
        : RestoreList(
            from: _from,
            files: _totalFiles,
            bytes: _totalBytes,
            left: [..._left, ..._failed],
            stale: _stale,
            renamed: _renamed,
          ).toJson(),
  );

  /// Reads what a restore before the app closed still had to do.
  void load() {
    if (AppStorage.root == null) return;
    _loadLeft();
    if (!AppStorage.readOnly) CloudAccounts.shared.finishRestore();
  }

  void _loadLeft() {
    var j = RestoreList.read();
    if (j == null) return;
    try {
      if (AppStorage.readOnly) {
        // The background backup: finishing is for the app, and until then
        // this library isn't one to back up.
        if (j['swapping'] != null) {
          PendingFiles.shared.replace(const [RestoreSwap.marker]);
        } else {
          _take(RestoreList.fromJson(j));
          _leaveOutArrived();
        }
        return;
      }
      // Closed before the restored library was in place: this is still the
      // old one, with what it had to do.
      while (j?['swapping'] is String &&
          !RestoreSwap.done(j!['swapping']! as String)) {
        j = (j['was'] as Map?)?.cast();
      }
      if (j == null) return RestoreList.write(null);
      final list = RestoreList.fromJson(j);
      if (j['swapping'] case final String token) {
        PrefsStore.load();
        _finishSwap(list, token, {
          ...(j['keep']! as List).cast<String>(),
        }, ((j['spare'] as Map?) ?? const {}).cast());
        Library.invalidateFiles();
        return;
      }
      _take(list);
      _stale = RestoreSwap.retry(_stale);
      // Closed before the library was saved with them.
      RestoreSwap.rename(_renamed);
      _leaveOutArrived();
      _saveLeft();
    } on Object catch (e) {
      debugPrint('Could not read what a restore has left: $e');
    }
  }

  /// Leaves out what's here already, and says the rest is on its way.
  void _leaveOutArrived() {
    final stale = {for (final s in _stale) s.path};
    _left = [
      for (final f in _left)
        if (stale.contains(f.path) || !AppStorage.file(f.path).existsSync()) f,
    ];
    PendingFiles.shared.replace([for (final f in _left) f.path]);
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
    _renamed = {};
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

  /// Deletes the replaced library's PDFs that were open, if they're closed.
  void _clearStale() {
    if (_stale.isEmpty) return;
    final had = _stale.length;
    _stale = RestoreSwap.retry(_stale);
    if (_stale.length < had) _saveLeft();
  }

  Future<void> _download() async {
    if (_downloading || _starting) return;
    _clearStale();
    final waits = {for (final s in _stale) s.path};
    bool ready(BackupFile f) => !waits.contains(f.path);
    if (!_left.any(ready)) {
      _retry?.cancel();
      if (_stale.isNotEmpty) {
        _retry = Timer(
          const Duration(seconds: 20),
          () => unawaited(_download()),
        );
      }
      return;
    }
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
      while (_left.any(ready) && turn == _turn) {
        // The score the user opened comes first.
        final wanted = PendingFiles.shared.wanted;
        final f = _left.firstWhere(
          (f) => f.path == wanted && ready(f),
          orElse: () => _left.firstWhere(ready),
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
        // Those of the replaced library may be closed by now.
        if (_error == null && _stale.isNotEmpty) unawaited(_download());
      }
    }
  }

  /// Forgets everything (tests).
  @visibleForTesting
  void reset() {
    _stopDownloading();
    _starting = false;
    _stale = [];
    _forget();
  }
}
