import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/library_check.dart';
import '../../../core/storage/library_replaced.dart';
import '../../../core/storage/pending_files.dart';
import '../../../core/storage/save_trouble.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_service.dart';
import '../../sync/cloud/sync_drive.dart';
import '../cloud/icloud_drive.dart';
import 'backup_folder.dart';
import 'backup_lock.dart';
import 'backup_place.dart';
import 'backup_upload.dart';
import 'place_drives.dart';
import 'save_timing.dart';

export 'backup_place.dart';

/// Opens the backup folder of a place (a fake one in tests).
typedef PlaceOpener = Future<SyncDrive> Function(BackupWhere where);

/// A save that was asked for: [keep] makes a copy that stays, [cellular]
/// allows mobile data this once.
typedef _Job = ({
  String place,
  DateTime? keep,
  bool cellular,
  Completer<bool> done,
});

/// The places the library is backed up to, each with its own settings
/// (`backup-places.json`, beside the library folder and not in it, so
/// restoring a backup never changes them), and the saving itself. A place
/// is brought up to date a moment after a change ([SaveTiming]), one place
/// at a time, while the app is open; on Android also in the background
/// (`backup_background.dart`). One that's [BackupPlace.manual] waits until
/// the user asks.
class BackupPlaces extends ChangeNotifier {
  BackupPlaces({PlaceOpener? open, Future<bool> Function()? metered})
    : _open = open ?? PlaceDrives.open,
      _metered = metered ?? PlaceDrives.onMobileData;

  /// Replaced in tests, with one on drives in memory.
  static BackupPlaces shared = BackupPlaces();

  final PlaceOpener _open;
  final Future<bool> Function() _metered;

  static const _file = 'backup-places.json';

  /// The place on this device that's there from the start.
  static BackupPlace _device() => BackupPlace(
    id: 'device',
    where: (kind: PlaceKind.device, ref: ''),
    since: DateTime.now(),
  );

  List<BackupPlace> _places = [_device()];
  bool _prompted = false;
  DateTime? _lastKept;

  final _jobs = <_Job>[];
  final _timing = SaveTiming();

  /// The copies read from each place, kept so they aren't read again.
  final _read = <String, Map<String, BackupCopy>>{};

  String? _running;
  bool _stop = false;

  /// The save under way was stopped only for a [hold] that leaves the
  /// library alone: it's made again after it. The one that is to be.
  bool _yields = false;
  _Job? _again;

  int _held = 0;
  int _chosen = 0;
  int _doneBytes = 0;
  int _totalBytes = 0;
  Future<void>? _working;

  List<BackupPlace> get places => List.unmodifiable(_places);

  BackupPlace? byId(String? id) => _places.where((p) => p.id == id).firstOrNull;

  /// The account of a cloud place; null when it was disconnected, and for
  /// other kinds.
  static CloudAccount? accountOf(BackupWhere where) =>
      where.kind == PlaceKind.cloud ? backupAccount(where.ref) : null;

  /// How [p] stands. One whose account is gone needs the user.
  static PlaceState stateOf(BackupPlace p) {
    if (p.kind == PlaceKind.cloud) {
      final account = accountOf(p.where);
      if (account == null || account.signedOut) return PlaceState.failing;
    }
    if (p.state == PlaceState.manual &&
        p.last == null &&
        shared.running == p.id) {
      return PlaceState.first;
    }
    return p.state;
  }

  /// The user answered the prompt to set backup up, or did it.
  bool get prompted => _prompted;

  /// When the user, or an assistant, last had a copy kept.
  DateTime? get lastKept => _lastKept;

  /// When the last change was saved, in any place.
  DateTime? get last => _places
      .map((p) => p.last)
      .nonNulls
      .fold(null, (a, b) => a == null || b.isAfter(a) ? b : a);

  /// A library without scores isn't backed up: it would only push out the
  /// backups that have some.
  static bool get libraryEmpty => Library.shared.scores.isEmpty;

  /// The place being saved to now.
  String? get running => _running;
  int get doneBytes => _doneBytes;
  int get totalBytes => _totalBytes;

  /// 0–1; null until it's known how much there is to save.
  double? get progress => _totalBytes == 0 ? null : _doneBytes / _totalBytes;

  // Settings

  static File? get _settings {
    final root = AppStorage.root;
    if (root == null) return null;
    return File('${root.parent.path}${Platform.pathSeparator}$_file');
  }

  /// Reads what's saved on this device (again when the background backup
  /// may have changed it).
  void load() {
    _readSettings();
    final noted = [_noteReplaced(), _noteSound(), _noteSignedIn().isNotEmpty];
    if (noted.contains(true)) _save();
  }

  /// Clears what each place says of damage once the library was found sound
  /// again, or repaired, at launch, or another took its place. Whether one
  /// did.
  bool _noteSound() {
    if (LibraryCheck.suspect) return false;
    var noted = false;
    for (final p in _places) {
      if (p.problem != PlaceProblem.damaged) continue;
      p.problem = null;
      noted = true;
    }
    return noted;
  }

  /// Clears what each place says of signing in again once its account was,
  /// from wherever that was done. Which did.
  List<BackupPlace> _noteSignedIn() {
    return [
      for (final p in _places)
        if (p.problem == PlaceProblem.signedOut &&
            p.kind == PlaceKind.cloud &&
            CloudAccounts.shared.byId(p.where.ref)?.signedOut == false)
          p..problem = null,
    ];
  }

  /// An account changed: the places that waited for it go on.
  void _accountsChanged() {
    final back = _noteSignedIn();
    if (back.isEmpty) return;
    // However short ago it was tried without.
    for (final p in back) {
      _timing.forget(p.id);
    }
    _save();
    _saveDue(retry: true);
  }

  /// Notes in each place the copy to keep for each time the library was
  /// replaced lately. Whether there was one to note.
  bool _noteReplaced() {
    final dates = LibraryReplaced.dates;
    var noted = false;
    for (final p in _places) {
      p.undo.removeWhere((at, _) => !LibraryReplaced.recent(at));
      for (final at in dates) {
        if (p.undo.containsKey(at)) continue;
        p
          ..undo[at] = p.current
          ..changed = true;
        noted = true;
      }
    }
    return noted;
  }

  void _readSettings() {
    final f = _settings;
    if (f == null || !f.existsSync()) return;
    // Changes that aren't in the file yet stay.
    if (SaveTrouble.shared.holds(f.path)) return;
    try {
      final j = (jsonDecode(f.readAsStringSync()) as Map)
          .cast<String, Object?>();
      _places = [
        for (final p in j['places']! as List)
          BackupPlace.fromJson((p as Map).cast()),
      ];
      _prompted = j['prompted'] == true;
      _lastKept = DateTime.tryParse(j['lastKept'] as String? ?? '');
      notifyListeners();
    } on Object catch (e) {
      debugPrint('Could not read $_file: $e');
    }
  }

  void _save() {
    notifyListeners();
    final f = _settings;
    if (f == null) return;
    saveJsonFile(
      f,
      'saving the backup settings',
      () => {
        'places': [for (final p in _places) p.toJson()],
        'prompted': _prompted,
        'lastKept': ?_lastKept?.toIso8601String(),
      },
    );
  }

  /// The prompt to set backup up was answered: it never shows again.
  void answerPrompt() {
    _prompted = true;
    _save();
  }

  /// The place that saves to [where] already, whichever way it's named;
  /// [but] isn't looked at. Each place clears the older copies it doesn't
  /// keep itself: two may not share a folder.
  Future<BackupPlace?> placeAt(BackupWhere where, {String? but}) async =>
      (await _sharing(where, but)).firstOrNull;

  Future<List<BackupPlace>> _sharing(BackupWhere where, String? but) async {
    final out = <BackupPlace>[];
    for (final p in [..._places]) {
      if (p.id == but) continue;
      try {
        if (await PlaceDrives.same(p.where, where)) out.add(p);
      } on Object catch (e) {
        debugPrint('Could not compare backup folders: $e');
      }
    }
    return out;
  }

  /// Backs up to [where] too from now on, starting now. The place it is
  /// already, if there's one.
  BackupPlace add(BackupWhere where) {
    final there = _places.where((p) => p.where == where).firstOrNull;
    final place =
        there ??
        (where.kind == PlaceKind.device
            ? _device()
            : BackupPlace(
                id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
                where: where,
                since: DateTime.now(),
              ));
    if (there == null) {
      // This device stays last, after the places that outlive it.
      final at = _places.indexWhere((p) => p.kind == PlaceKind.device);
      _places = [..._places]
        ..insert(at < 0 || !place.away ? _places.length : at, place);
      _noteReplaced();
    }
    _prompted = true;
    _save();
    unawaited(save(place.id));
    return place;
  }

  /// Stops backing up to the place [id]. The backups there are kept.
  void remove(String id) {
    if (_running == id) _halt();
    _dropJobs((j) => j.place == id);
    _places = [
      for (final p in _places)
        if (p.id != id) p,
    ];
    _read.remove(id);
    _timing.forget(id);
    _prompted = true;
    _save();
  }

  /// Changes the settings of the place [id]. Whatever changes what goes
  /// in is saved with the next change; [now] saves at once. [contents]
  /// false: what goes in stays the same, so a manual place lacks nothing.
  void change(
    String id,
    void Function(BackupPlace p) f, {
    bool now = false,
    bool contents = true,
  }) {
    final p = byId(id);
    if (p == null) return;
    f(p);
    if (contents || !p.manual) {
      p
        ..changed = true
        ..changes += 1;
    }
    _timing.touched();
    _save();
    if (now) unawaited(save(id));
  }

  /// Backs the place [id] up to [where] from now on: another account, or
  /// another folder. What's in the old one is kept. Not where another place
  /// is ([placeAt] says so first).
  void move(String id, BackupWhere where) {
    final p = byId(id);
    if (p == null) return;
    if (_places.any((o) => o.id != id && o.where == where)) return;
    if (_running == id) _halt();
    if (p.where != where) {
      p
        ..where = where
        ..since = DateTime.now()
        ..last = null
        ..current = null;
      _read.remove(id);
    }
    p
      ..skipped = 0
      ..changed = true
      ..paused = false
      ..problem = null;
    _save();
    unawaited(save(id));
  }

  // Opening a place

  /// [where]'s folder, not listed.
  Future<SyncDrive> openDrive(BackupWhere where) => _open(where);

  /// Opens [where]'s folder and lists it.
  Future<BackupFolder> openFolder(BackupWhere where) async {
    final id = _places.where((p) => p.where == where).firstOrNull?.id;
    final folder = BackupFolder(
      await _open(where),
      shared: where.kind != PlaceKind.device,
      read: id == null ? null : _read[id] ??= {},
    );
    await folder.open();
    return folder;
  }

  // Saving

  /// Brings the place [id] up to date, after any save under way. False
  /// when that wasn't possible; the place says why.
  Future<bool> save(String id, {DateTime? keep, bool cellular = false}) {
    final waiting = _jobs
        .where((j) => j.place == id && j.keep == null && !j.cellular)
        .firstOrNull;
    if (waiting != null && keep == null && !cellular) {
      return waiting.done.future;
    }
    final done = Completer<bool>();
    _jobs.add((place: id, keep: keep, cellular: cellular, done: done));
    unawaited(_work());
    return done.future;
  }

  /// Keeps a copy of the library as it is now until the user deletes it,
  /// in the places [ids], or in all that have had their first backup. How
  /// many have it. [at] dates it, when others are kept of the same moment.
  Future<int> keepCopy({Iterable<String>? ids, DateTime? at}) async {
    final when = at ?? DateTime.now();
    _keeping++;
    notifyListeners();
    final made = await Future.wait([
      for (final id in ids ?? keepers) save(id, keep: when),
    ]);
    _keeping--;
    final count = made.where((ok) => ok).length;
    if (count > 0) {
      _lastKept = when;
      _save();
    } else {
      notifyListeners();
    }
    return count;
  }

  int _keeping = 0;

  /// A copy to keep is being made.
  bool get keeping => _keeping > 0;

  /// The places a copy to keep goes to: all that have had their first
  /// backup.
  List<String> get keepers => [
    for (final p in _places)
      if (p.last != null && !p.paused) p.id,
  ];

  /// Stops the first backup of the place [id] after the file being
  /// uploaded (or before it began), until [resume].
  void pause(String id) {
    if (_running == id) _halt();
    _dropJobs((j) => j.place == id);
    byId(id)?.paused = true;
    _save();
  }

  /// Places the user goes on with: their problem counts as over once a save
  /// really begins.
  final _resumed = <String>{};

  /// Goes on with the place [id]: after [pause], or a problem.
  Future<bool> resume(String id, {bool cellular = false}) {
    byId(id)?.paused = false;
    _resumed.add(id);
    _save();
    return save(id, cellular: cellular);
  }

  /// Stops after the file being uploaded, to go on later.
  void stop() {
    _halt();
    _dropJobs((_) => true);
  }

  /// Stops the save under way for good.
  void _halt() {
    _stop = true;
    _yields = false;
  }

  void _dropJobs(bool Function(_Job j) which) {
    final gone = [..._jobs.where(which)];
    _jobs.removeWhere(gone.contains);
    for (final j in gone) {
      j.done.complete(false);
    }
  }

  /// Runs [f] with nothing being saved: a restore replaces the files a
  /// save would read, and afterwards every place has changes to come
  /// ([changed] false: the library itself isn't touched, and a save it
  /// stopped is made again).
  Future<T> hold<T>(Future<T> Function() f, {bool changed = true}) async {
    _held++;
    if (changed) {
      _halt();
      // It was asked for the library that goes now.
      if (_again case final j?) _dropJobs((k) => k.done == j.done);
    } else if (_running != null && !_stop) {
      _stop = _yields = true;
    }
    try {
      await _working;
      return await f();
    } finally {
      _held--;
      if (changed) {
        for (final p in _places) {
          p
            ..changed = true
            ..changes += 1;
        }
        _noteReplaced();
        _noteSound();
        _save();
      }
      unawaited(_work());
    }
  }

  /// A copy is being looked at to restore it ([on]), or no longer: nothing
  /// is saved by itself meanwhile, as that could replace it.
  void choosing({required bool on}) => _chosen += on ? 1 : -1;

  Future<void> _work() =>
      _working ??= _drain().whenComplete(() => _working = null);

  Future<void> _drain() async {
    // Nothing starts within the call that asked for it.
    await null;
    while (_jobs.isNotEmpty && _held == 0) {
      final job = _jobs.removeAt(0);
      var ok = false;
      try {
        ok = await _run(job);
      } on Object catch (e) {
        debugPrint('Backup failed: $e');
      }
      final again = _yields && !ok;
      _yields = false;
      if (again) {
        _jobs.insert(0, _again = job);
        continue;
      }
      if (!job.done.isCompleted) job.done.complete(ok);
    }
  }

  /// Whether a backup can be made at all just now.
  static bool get _ready =>
      AppStorage.root != null &&
      !libraryEmpty &&
      // It would lack the files a restore is still downloading.
      PendingFiles.shared.isEmpty &&
      // Changes that aren't saved would be missing from it, and the room
      // it takes may be what they lack.
      !SaveTrouble.shared.unsaved;

  /// Throws a [NeedsWifi] when there's only mobile data, and [job] may not
  /// use it for [place].
  Future<void> _checkWifi(BackupPlace place, _Job job) async {
    if (place.kind != PlaceKind.cloud || job.cellular) return;
    if ((byId(place.id) ?? place).cellular) return;
    if (await _metered()) throw const NeedsWifi();
  }

  Future<bool> _run(_Job job) async {
    final place = byId(job.place);
    final resumed = _resumed.remove(job.place);
    if (place == null || !_ready) return false;
    final lock = BackupLock.take();
    if (lock == null) {
      _timing.tried(place.id);
      return false;
    }
    _running = place.id;
    _timing.began(place.id);
    _stop = _yields = false;
    _again = null;
    _doneBytes = _totalBytes = 0;
    if (resumed && place.problem != null) {
      place.problem = null;
      _save();
    }
    notifyListeners();
    final where = place.where;
    // What may be asked to go in from here on, or changed, may not be in it.
    var changes = place.changes;
    int? readAt;
    SavedCopy? made;
    PlaceProblem? problem;
    try {
      if (LibraryCheck.suspect) {
        // What's there is the last good copy.
        problem = PlaceProblem.damaged;
      } else {
        await _checkWifi(place, job);
        final folder = await openFolder(where);
        final sharing = await _sharing(where, place.id);
        for (var again = 2; ; again--) {
          try {
            made = await uploadBackup(
              folder: folder,
              lock: lock,
              place: place,
              sharing: sharing,
              keep: job.keep,
              stopped: () => _stop,
              // Wi-Fi may go while it's saved.
              beforeFile: () => _checkWifi(place, job),
              onRead: () {
                // The other places lack what changed since the last look,
                // too.
                if (_noteChanges()) changes++;
                readAt = AppStorage.revision;
              },
              onProgress: (done, total) {
                _doneBytes = done;
                _totalBytes = total;
                notifyListeners();
              },
            );
            break;
          } on LibraryChanged catch (e) {
            // The user is at work on it: this save starts again.
            debugPrint('$e');
            if (again == 0) break;
            changes = byId(place.id)?.changes ?? changes;
          }
        }
      }
    } on Object catch (e) {
      debugPrint('Could not back up: $e');
      problem = PlaceProblem.of(e);
      _yields = false;
      if (problem == PlaceProblem.signedOut && where.kind == PlaceKind.cloud) {
        CloudAccounts.shared.setSignedOut(where.ref, true);
      }
    } finally {
      lock.release();
      _running = null;
    }
    // Read again: the app and its background backup each hold the places,
    // and the other may have changed them.
    load();
    // The first backup sends everything, which says nothing of the next.
    _timing.tried(place.id, sent: place.last == null ? 0 : made?.sent ?? 0);
    final p = byId(place.id);
    // Removed, or moved elsewhere, meanwhile.
    if (p == null || p.where != where) {
      notifyListeners();
      return false;
    }
    if (made != null) {
      p
        ..last = DateTime.now()
        ..current = BackupFolder.pathOf(made.copy)
        ..skipped = made.skipped
        ..changed = AppStorage.revision != readAt || p.changes != changes
        ..problem = null;
      _timing.began(p.id);
    } else if (problem != null) {
      p.problem = problem;
    }
    if (readAt case final at?) _timing.read(at);
    _save();
    return made != null;
  }

  // Noticing changes

  Timer? _tick;
  AppLifecycleListener? _lifecycle;
  StreamSubscription<List<ConnectivityResult>>? _network;
  bool _listens = false;

  /// Saves changes from now on: those from last time a minute after
  /// launch, so opening the app goes first, then each a moment after it's
  /// made, and at once when the app is put away.
  void start() {
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        load();
        _saveDue(retry: true);
      },
      onHide: () => _saveDue(away: true),
    );
    _tick ??= Timer(const Duration(minutes: 1), () {
      _saveDue(retry: true);
      _tick = Timer.periodic(const Duration(seconds: 5), (_) => _saveDue());
    });
    if (!_listens) CloudAccounts.shared.addListener(_accountsChanged);
    _listens = true;
    try {
      _network ??= Connectivity().onConnectivityChanged.listen((r) {
        if (!PlaceDrives.mobileOnly(r) &&
            !r.contains(ConnectivityResult.none)) {
          _saveDue(retry: true);
        }
      }, onError: (Object _) {});
    } on Object catch (e) {
      debugPrint('Network changes aren’t noticed: $e');
    }
  }

  /// Marks every place as having changes to come when something changed
  /// since the last look. Whether it did.
  bool _noteChanges() {
    if (!_timing.look(AppStorage.revision)) return false;
    // The background backup may have saved to them since.
    load();
    for (final p in _places) {
      p
        ..changed = true
        ..changes += 1;
    }
    _save();
    return true;
  }

  /// Notes what changed, and saves to the places whose turn it is. [away]:
  /// the app is being put away, so there may be no later. [retry]: what
  /// kept a place from being reached may have passed.
  void _saveDue({bool away = false, bool retry = false}) {
    _noteChanges();
    if (retry) {
      for (final p in _places) {
        if (p.problem != null || p.id == _running) _timing.ask(p.id);
      }
    }
    if (_held + _chosen > 0 || _running != null || !_ready) return;
    for (final p in _places) {
      if (!p.changed || p.paused || p.manual) continue;
      if (accountOf(p.where)?.signedOut ?? false) continue;
      if (_timing.due(p, away: away, retry: retry)) unawaited(save(p.id));
    }
  }

  /// Saves to every place that has changes to come (the background
  /// backup).
  Future<void> saveChanged() async {
    load();
    await Future.wait([
      for (final p in _places)
        if (p.changed && !p.paused && !p.manual) save(p.id),
    ]);
  }

  /// Waits until nothing is being saved (tests).
  @visibleForTesting
  Future<void> settled() async {
    while (_working != null) {
      await _working;
    }
  }

  /// Forgets everything (tests).
  @visibleForTesting
  void reset() {
    stop();
    _tick?.cancel();
    _tick = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    unawaited(_network?.cancel());
    _network = null;
    CloudAccounts.shared.removeListener(_accountsChanged);
    _listens = false;
    _places = [_device()];
    _read.clear();
    _prompted = false;
    _lastKept = null;
  }
}
