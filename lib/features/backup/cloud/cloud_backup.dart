import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/auto_backup.dart';
import '../../../core/storage/pending_files.dart';
import '../../../core/storage/save_trouble.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_service.dart';
import '../../sync/cloud/sync_drive.dart';
import '../../sync/cloud/sync_drives.dart';
import 'cloud_backup_folder.dart';
import 'cloud_backup_lock.dart';
import 'cloud_backup_upload.dart';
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
  int _lastSkipped = 0;
  DateTime? _since;
  CloudBackupProblem? _problem;
  bool _prompted = false;

  bool _running = false;
  bool _paused = false;
  bool _stop = false;

  /// When a due backup was last tried without one being made, and whether
  /// the try before it found another backup being made.
  DateTime? _tried;
  bool _blocked = false;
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

  /// How many files belonged in the last backup but couldn't be read.
  int get lastSkipped => _lastSkipped;

  /// Days since the last backup, or since cloud backup was set up when
  /// none was made.
  int get daysWithout => switch (_last ?? _since) {
    final from? => DateTime.now().difference(from).inDays,
    null => 0,
  };

  /// A library without scores isn't backed up: it would only push out the
  /// backups that have some.
  static bool get libraryEmpty => Library.shared.scores.isEmpty;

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

  /// How long past due a backup may be before it's [late].
  static const _patience = Duration(days: 3);

  /// How long a try counts for [failing]: longer than the half hour
  /// between two while the app is open.
  static const _recent = Duration(hours: 2);

  /// The automatic backup is more than three days past due, whatever the
  /// reason. The first is due from the day cloud backup was set up.
  bool get late {
    if (!setUp || !_on || libraryEmpty) return false;
    final due = _last == null ? _since : _every.after(_last);
    return due != null && DateTime.now().isAfter(due.add(_patience));
  }

  /// Something needs the user: a problem that won't pass, or a [late]
  /// backup. That one only once it was tried just now: opened after a long
  /// time, the app makes the backup before it complains.
  bool get failing {
    if (_running || !setUp) return false;
    if (_problem case final p? when !p.passing) return true;
    final tried = _tried;
    return late && tried != null && DateTime.now().difference(tried) < _recent;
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
    // Changes that aren't in the file yet stay.
    if (!_running && !SaveTrouble.shared.holds(_file?.path ?? '')) _read();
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
      _lastSkipped = j['lastSkipped'] as int? ?? 0;
      _problem = CloudBackupProblem.values.asNameMap()[j['problem']];
      _prompted = j['prompted'] == true;
      _since = DateTime.tryParse(j['since'] as String? ?? '');
      if (_since == null && _account != null) {
        // Set up before this was saved: counted from now, and kept.
        _since = DateTime.now();
        return _save();
      }
      notifyListeners();
    } on Object catch (e) {
      debugPrint('Could not read cloud-backup.json: $e');
    }
  }

  void _save() {
    notifyListeners();
    final f = _file;
    if (f == null) return;
    saveJsonFile(
      f,
      'saving the cloud backup settings',
      () => {
        'account': ?_account,
        'on': _on,
        'every': _every.name,
        'cellular': _cellular,
        'audio': _audio,
        'last': ?_last?.toIso8601String(),
        'lastScores': _lastScores,
        'lastBytes': _lastBytes,
        'lastSkipped': _lastSkipped,
        'since': ?_since?.toIso8601String(),
        'problem': ?_problem?.name,
        'prompted': _prompted,
      },
    );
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
      _lastScores = _lastBytes = _lastSkipped = 0;
      _since = DateTime.now();
    }
    _since ??= DateTime.now();
    _tried = null;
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
    _lastSkipped = 0;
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

  /// Takes back a [pause] that wasn't the user's.
  void unpause() {
    if (!_paused) return;
    _paused = false;
    notifyListeners();
  }

  /// Makes an automatic backup if one is due.
  Future<void> runIfDue() async {
    // The background backup may have made one.
    load();
    final due = nextDue;
    if (due == null || DateTime.now().isBefore(due)) return;
    if (_paused) {
      _tried = DateTime.now();
      notifyListeners();
      return;
    }
    await run();
  }

  /// Makes a backup now. Does nothing while one is being made (here or in
  /// the background), files are still downloading from a restore, or the
  /// library is empty ([libraryEmpty]).
  Future<void> run() async {
    final account = this.account;
    if (account == null || _running || AppStorage.root == null) return;
    if (PendingFiles.shared.isNotEmpty) return;
    if (libraryEmpty) return _nothingToDo(account);
    final lock = CloudBackupLock.take();
    if (lock == null) {
      // Once, the background backup is at it. Half an hour later it isn't.
      if (_blocked) _tried = DateTime.now();
      _blocked = true;
      notifyListeners();
      return;
    }
    _blocked = false;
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
      final (:info, :skipped) = made;
      _last = info.made;
      _lastScores = info.scores;
      _lastBytes = info.bytes;
      _lastSkipped = skipped;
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
      _tried = DateTime.now();
      _save();
    }
  }

  /// The library is empty: whatever kept it from being backed up no longer
  /// matters, except that the account needs the user.
  void _nothingToDo(CloudAccount account) {
    load();
    if (!_paused && (_problem == null || account.signedOut)) return;
    _paused = false;
    if (!account.signedOut) _problem = null;
    _save();
  }

  Future<MadeBackup?> _make(CloudAccount account, CloudBackupLock lock) async {
    final settings = AutoBackup.shared.settings;
    final bindings = AutoBackup.shared.bindings;
    final audio = _audio;
    return uploadCloudBackup(
      folder: await openFolder(account),
      lock: lock,
      settings: settings,
      bindings: bindings,
      audio: audio,
      include: (p) => !_skipped(p) && (audio || !isAudio(p)),
      stopped: () => _stop,
      onProgress: (done, total) {
        _doneBytes = done;
        _totalBytes = total;
        notifyListeners();
      },
    );
  }

  /// What never goes in: pictures made again from the PDFs, and sync's
  /// notes on this device's files.
  static bool _skipped(String path) =>
      path.startsWith('thumbs/') || path == 'sync_files.json';

  static bool isAudio(String path) =>
      path.startsWith('audio/') && !path.endsWith('.json');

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
    _account = _last = _problem = _since = _tried = null;
    _blocked = false;
    _on = _audio = true;
    _every = BackupEvery.day;
    _cellular = _prompted = _paused = _running = false;
    _lastScores = _lastBytes = _lastSkipped = _doneBytes = _totalBytes = 0;
  }
}
