import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import '../../../core/device_id.dart';
import '../../../core/device_name.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/auto_backup.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/pending_files.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_service.dart';
import '../../sync/cloud/sync_drive.dart';
import '../../sync/cloud/sync_drives.dart';
import '../../sync/local/fingerprints.dart';
import 'cloud_backup_folder.dart';
import 'cloud_backup_lock.dart';
import 'icloud_drive.dart';

/// Why the last cloud backup didn't finish.
enum CloudBackupProblem {
  /// The account must sign in again.
  signedOut,

  /// The cloud storage is full.
  full,

  /// The service couldn't be reached.
  offline,

  /// Only mobile data, which isn't allowed ([CloudBackup.cellular]).
  needsWifi,
  failed;

  static CloudBackupProblem of(Object e) => switch (e) {
    DriveError(problem: DriveProblem.auth) => signedOut,
    DriveError(problem: DriveProblem.full) => full,
    DriveError(problem: DriveProblem.unreachable) => offline,
    _ => failed,
  };

  /// Passes on its own: nothing for the user to fix.
  bool get passing => this == offline || this == needsWifi;
}

/// Opens the backup folder of an account (a fake one in tests).
typedef DriveOpener = Future<SyncDrive> Function(CloudAccount account);

/// Backs the library up to the user's own cloud storage (see
/// [CloudBackupFolder]): each file once, then a dated backup naming them.
/// Its settings live beside the library folder, not in it, so restoring a
/// backup never changes them. A backup is made when one is due: a minute
/// after launch, every half hour while the app is open, and in the
/// background on Android (`cloud_background.dart`).
class CloudBackup extends ChangeNotifier {
  CloudBackup({DriveOpener? open, Future<bool> Function()? metered})
    : _openDrive =
          open ??
          ((a) async => a.service == CloudService.iCloudDrive
              ? ICloudDrive()
              : await openSyncDrive(a, path: CloudBackupFolder.path)),
      _metered = metered ?? _onMobileData;

  /// Replaced in tests, with one on a drive in memory.
  static CloudBackup shared = CloudBackup();

  final DriveOpener _openDrive;
  final Future<bool> Function() _metered;

  String? _account;
  bool _on = true;
  BackupEvery _every = BackupEvery.day;
  bool _cellular = false;
  bool _audio = true;
  DateTime? _last;
  int _lastScores = 0;
  int _lastBytes = 0;
  CloudBackupProblem? _problem;
  bool _prompted = false;

  bool _running = false;
  bool _paused = false;
  bool _stop = false;
  int _doneBytes = 0;
  int _totalBytes = 0;

  /// The account backups go to; null until cloud backup is set up (or
  /// once the account is disconnected).
  CloudAccount? get account => switch (_account) {
    final id? => backupAccount(id),
    null => null,
  };

  bool get setUp => account != null;

  /// Whether backups are made on their own.
  bool get on => _on;
  BackupEvery get every => _every;

  /// Whether mobile data may be used.
  bool get cellular => _cellular;

  /// Whether recordings and practice tracks go in.
  bool get audio => _audio;

  /// When the last backup finished, what it held.
  DateTime? get last => _last;
  int get lastScores => _lastScores;
  int get lastBytes => _lastBytes;

  CloudBackupProblem? get problem => _problem;
  bool get running => _running;

  /// Stopped by the user part way; what was uploaded is kept.
  bool get paused => _paused;

  int get doneBytes => _doneBytes;
  int get totalBytes => _totalBytes;

  /// 0–1; null until it's known how much there is to upload.
  double? get progress => _totalBytes == 0 ? null : _doneBytes / _totalBytes;

  /// The user said Not now to the prompt to set it up, or set it up.
  bool get prompted => _prompted;

  /// Something needs the user: a problem that won't pass, or one that has
  /// kept backups from being made for three days past due.
  bool get failing {
    final p = _problem;
    if (p == null || _running || !setUp) return false;
    if (!p.passing) return true;
    final last = _last;
    return last != null &&
        DateTime.now().isAfter(_every.after(last).add(const Duration(days: 3)));
  }

  /// When the next automatic backup is due; null when off.
  DateTime? get nextDue => setUp && _on ? _every.after(_last) : null;

  static File? get _file {
    final root = AppStorage.root;
    if (root == null) return null;
    return File(
      '${root.parent.path}${Platform.pathSeparator}cloud-backup.json',
    );
  }

  /// Reads what's saved on this device (again when the background backup
  /// may have changed it).
  void load() {
    if (!_running) _read();
  }

  void _read() {
    final f = _file;
    if (f == null || !f.existsSync()) return;
    try {
      final j = (jsonDecode(f.readAsStringSync()) as Map)
          .cast<String, Object?>();
      _account = j['account'] as String?;
      _on = j['on'] != false;
      _every = BackupEvery.values.asNameMap()[j['every']] ?? BackupEvery.day;
      _cellular = j['cellular'] == true;
      _audio = j['audio'] != false;
      _last = DateTime.tryParse(j['last'] as String? ?? '');
      _lastScores = j['lastScores'] as int? ?? 0;
      _lastBytes = j['lastBytes'] as int? ?? 0;
      _problem = CloudBackupProblem.values.asNameMap()[j['problem']];
      _prompted = j['prompted'] == true;
      notifyListeners();
    } on Object catch (e) {
      debugPrint('Could not read cloud-backup.json: $e');
    }
  }

  void _save() {
    notifyListeners();
    final f = _file;
    if (f == null) return;
    try {
      f.writeAsStringSync(
        jsonEncode({
          'account': ?_account,
          'on': _on,
          'every': _every.name,
          'cellular': _cellular,
          'audio': _audio,
          'last': ?_last?.toIso8601String(),
          'lastScores': _lastScores,
          'lastBytes': _lastBytes,
          'problem': ?_problem?.name,
          'prompted': _prompted,
        }),
        flush: true,
      );
    } on Object catch (e) {
      debugPrint('Could not save cloud-backup.json: $e');
    }
  }

  set on(bool value) {
    _on = value;
    _save();
  }

  set every(BackupEvery value) {
    _every = value;
    _save();
  }

  set cellular(bool value) {
    _cellular = value;
    _save();
  }

  set audio(bool value) {
    _audio = value;
    _save();
  }

  /// The prompt to set it up was answered: it never shows again.
  void answerPrompt() {
    _prompted = true;
    _save();
  }

  /// Backs up to [account] from now on. The last backup is forgotten
  /// when it was made to another account.
  void use(CloudAccount account) {
    if (_account != account.id) {
      _last = null;
      _lastScores = 0;
      _lastBytes = 0;
    }
    _account = account.id;
    _on = true;
    _paused = false;
    _prompted = true;
    _problem = null;
    _save();
  }

  /// After [backup] was restored from [account]: goes on backing up
  /// there, the next one when it would have been due.
  void restored(CloudAccount account, CloudBackupInfo backup) {
    use(account);
    _last = backup.made;
    _lastScores = backup.scores;
    _lastBytes = backup.bytes;
    _save();
  }

  /// [account]'s backup folder, not listed.
  Future<SyncDrive> openDrive(CloudAccount account) => _openDrive(account);

  /// Opens [account]'s backup folder and lists it.
  Future<CloudBackupFolder> openFolder(CloudAccount account) async {
    final folder = CloudBackupFolder(await _openDrive(account));
    await folder.open();
    return folder;
  }

  static Future<bool> _onMobileData() async {
    try {
      final r = await Connectivity().checkConnectivity();
      return r.contains(ConnectivityResult.mobile) &&
          !r.contains(ConnectivityResult.wifi) &&
          !r.contains(ConnectivityResult.ethernet);
    } on Object {
      return false;
    }
  }

  /// Backs up to [account] from now on, starting now. A backup still
  /// uploading to another account stops first.
  Future<void> switchTo(CloudAccount account) async {
    use(account);
    _stop = true;
    while (_running) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (_account == account.id) await run();
  }

  /// Stops after the file being uploaded, to go on when next due.
  void stop() => _stop = true;

  /// Stops after the file being uploaded, until the user resumes it.
  void pause() {
    if (!_running) return;
    _stop = true;
    _paused = true;
    notifyListeners();
  }

  /// Makes an automatic backup if one is due.
  Future<void> runIfDue() async {
    // The background backup may have made one.
    load();
    final due = nextDue;
    if (due == null || _paused || DateTime.now().isBefore(due)) return;
    await run();
  }

  /// Makes a backup now. Does nothing while one is being made (here or in
  /// the background) or files are still downloading from a restore.
  Future<void> run() async {
    final account = this.account;
    if (account == null || _running || AppStorage.root == null) return;
    if (PendingFiles.shared.isNotEmpty) return;
    final lock = CloudBackupLock.take();
    if (lock == null) return;
    _running = true;
    _stop = false;
    _paused = false;
    _doneBytes = 0;
    _totalBytes = 0;
    notifyListeners();
    // Read again ([_read]) once it ends: the app and its background backup
    // each hold the settings, and the other may have changed them.
    try {
      if (!_cellular && await _metered()) {
        _problem = CloudBackupProblem.needsWifi;
        return;
      }
      final made = await _make(account, lock);
      _read();
      // Another account was chosen meanwhile: this one is not its backup.
      if (made == null || _account != account.id) return;
      _last = made.made;
      _lastScores = made.scores;
      _lastBytes = made.bytes;
      _problem = null;
    } on Object catch (e) {
      debugPrint('Cloud backup failed: $e');
      _read();
      final problem = CloudBackupProblem.of(e);
      if (problem == CloudBackupProblem.signedOut) {
        CloudAccounts.shared.setSignedOut(account.id, true);
      }
      if (_account == account.id) _problem = problem;
    } finally {
      lock.release();
      _running = false;
      _save();
    }
  }

  /// What never goes in: pictures made again from the PDFs, and sync's
  /// notes on this device's files.
  static bool _skipped(String path) =>
      path.startsWith('thumbs/') || path == 'sync_files.json';

  static bool isAudio(String path) =>
      path.startsWith('audio/') && !path.endsWith('.json');

  /// Uploads what the folder lacks, then adds the backup. Null when
  /// paused.
  Future<CloudBackupInfo?> _make(
    CloudAccount account,
    CloudBackupLock lock,
  ) async {
    final settings = AutoBackup.shared.settings;
    final bindings = AutoBackup.shared.bindings;
    final folder = await openFolder(account);
    final prints = Fingerprints.load();
    return Backups.withContents(
      settings: settings,
      bindings: bindings,
      include: (p) => !_skipped(p) && (_audio || !isAudio(p)),
      (onDisk, made) async {
        // Documents can be saved again while the PDFs upload: what goes
        // up is what they are now.
        final inMemory = <String, Uint8List>{
          for (final e in made.entries) e.key: Uint8List.fromList(e.value),
        };
        final files = <BackupFile>[
          for (final e in inMemory.entries)
            (path: e.key, hash: hashBytes(e.value), size: e.value.length),
        ];
        final source = <String, File>{};
        final stamps = <String, (int, DateTime)>{};
        for (final MapEntry(key: path, value: at) in onDisk.entries) {
          if (_stop) return null;
          final f = File(at);
          if (!f.existsSync()) continue;
          if (path.endsWith('.json')) {
            final bytes = inMemory[path] = await f.readAsBytes();
            files.add((path: path, hash: hashBytes(bytes), size: bytes.length));
            continue;
          }
          final stat = f.statSync();
          final hash = path == LibraryDb.fileName
              ? await hashFile(f)
              : (await prints.of(path))?.hash;
          if (hash == null) continue;
          files.add((path: path, hash: hash, size: stat.size));
          source[path] = f;
          stamps[path] = (stat.size, stat.modified);
          lock.touch();
        }
        await prints.save();

        final seen = <String>{};
        final missing = [
          for (final f in files)
            if (!folder.has(f) && seen.add(f.hash)) f,
        ];
        _totalBytes = missing.fold(0, (sum, f) => sum + f.size);
        notifyListeners();
        for (final f in missing) {
          if (_stop) return null;
          final at = CloudBackupFolder.fileAt(f.hash);
          if (inMemory[f.path] case final bytes?) {
            await folder.drive.write(at, bytes);
          } else {
            final file = source[f.path]!;
            await folder.drive.upload(at, file);
            final now = file.statSync();
            if ((now.size, now.modified) != stamps[f.path]) {
              // Edited while it uploaded: that content isn't this hash's.
              await folder.drive.delete(at);
              throw StateError('${f.path} changed during the backup');
            }
          }
          lock.touch();
          _doneBytes += f.size;
          notifyListeners();
        }
        final library = Library.shared;
        final info = CloudBackupInfo(
          deviceId: DeviceId.current,
          deviceName: DeviceName.current,
          made: DateTime.now(),
          scores: library.scores.length,
          setlists: library.setlists.length,
          parts: {
            if (settings) BackupPart.settings,
            if (bindings) BackupPart.bindings,
          },
          audio: _audio,
          schema: LibraryDb.version,
          files: files,
        );
        await folder.add(info);
        try {
          await folder.prune(info.deviceId);
        } on Object catch (e) {
          // The backup is made: old ones go next time.
          debugPrint('Could not clear old cloud backups: $e');
        }
        return info;
      },
    );
  }

  Timer? _timer;
  Timer? _launch;
  AppLifecycleListener? _lifecycle;

  /// Makes a backup if one is due a minute after launch, then checks
  /// every half hour, and when the app comes back to the front (a tablet
  /// may have held the timer while it was away).
  void start() {
    _lifecycle ??= AppLifecycleListener(onResume: () => unawaited(runIfDue()));
    _timer ??= Timer.periodic(
      const Duration(minutes: 30),
      (_) => unawaited(runIfDue()),
    );
    _launch ??= Timer(const Duration(seconds: 60), () => unawaited(runIfDue()));
  }

  /// Forgets everything (tests).
  @visibleForTesting
  void reset() {
    _timer?.cancel();
    _launch?.cancel();
    _timer = _launch = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    _account = _last = _problem = null;
    _on = _audio = true;
    _every = BackupEvery.day;
    _cellular = _prompted = _paused = _running = false;
    _lastScores = _lastBytes = _doneBytes = _totalBytes = 0;
  }
}
