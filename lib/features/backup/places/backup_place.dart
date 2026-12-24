import '../../../core/storage/library_recovery.dart' show DamagedCopy;
import '../../sync/cloud/sync_drive.dart';
import 'checkpoints.dart';

/// What kind of place keeps backups.
enum PlaceKind {
  /// An account of a cloud service.
  cloud,

  /// The app's own backups folder on this device.
  device,

  /// A folder the user chose: a USB drive, a network share.
  folder,
}

/// Where backups are: a cloud account ([ref] is its id), this device
/// ([ref] is empty, or another folder the user chose for it), or a folder
/// ([ref] is its path).
typedef BackupWhere = ({PlaceKind kind, String ref});

Map<String, Object?> whereToJson(BackupWhere w) => {
  'kind': w.kind.name,
  'ref': w.ref,
};

BackupWhere? whereFromJson(Object? j) {
  if (j is! Map) return null;
  final kind = PlaceKind.values.asNameMap()[j['kind']];
  return kind == null ? null : (kind: kind, ref: j['ref'] as String? ?? '');
}

/// Thrown by a save that would go on over mobile data, which isn't allowed
/// ([BackupPlace.cellular]).
class NeedsWifi implements Exception {
  const NeedsWifi();
}

/// Why the last save to a place didn't finish.
enum PlaceProblem {
  /// The account must sign in again.
  signedOut,

  /// There's no room left there.
  full,

  /// The service couldn't be reached, or the drive isn't connected.
  offline,

  /// Only mobile data, which isn't allowed ([BackupPlace.cellular]).
  needsWifi,

  /// The library here is damaged: the copy there stays as it was.
  damaged,
  failed;

  static PlaceProblem of(Object e) => switch (e) {
    DriveError(problem: DriveProblem.auth) => signedOut,
    DriveError(problem: DriveProblem.full) => full,
    DriveError(problem: DriveProblem.unreachable) => offline,
    DamagedCopy() => damaged,
    NeedsWifi() => needsWifi,
    _ => failed,
  };

  /// Passes on its own: nothing for the user to fix.
  bool get passing => this == offline || this == needsWifi;
}

/// How a place stands.
enum PlaceState {
  /// It has every change (or is about to: changes are saved a moment after
  /// they're made).
  ok,

  /// Its first backup isn't finished.
  first,

  /// The user stopped its first backup part way.
  paused,

  /// Changes wait for Wi-Fi.
  wifi,

  /// Changes wait until it can be reached again.
  offline,

  /// It's backed up by hand ([BackupPlace.manual]) and lacks what changed
  /// since.
  manual,

  /// It needs the user ([BackupPlace.problem]), or hasn't been reached
  /// for days.
  failing,
}

/// One place backups are kept, with its own settings and how it stands.
/// Change one only through `BackupPlaces.change`, which saves it.
class BackupPlace {
  BackupPlace({
    required this.id,
    required this.where,
    required this.since,
    this.audio = true,
    this.settings = true,
    this.bindings = true,
    this.cellular = false,
    this.manual = false,
    this.older = true,
    this.every = CheckpointEvery.week,
    this.keep = 5,
  });

  factory BackupPlace.fromJson(Map<String, Object?> j) =>
      BackupPlace(
          id: j['id']! as String,
          where: whereFromJson(j['where'])!,
          since:
              DateTime.tryParse(j['since'] as String? ?? '') ?? DateTime.now(),
          audio: j['audio'] != false,
          settings: j['settings'] != false,
          bindings: j['bindings'] != false,
          cellular: j['cellular'] == true,
          manual: j['manual'] == true,
          older: j['older'] != false,
          every:
              CheckpointEvery.values.asNameMap()[j['every']] ??
              CheckpointEvery.week,
          keep: ((j['keep'] as num?)?.toInt() ?? 5).clamp(1, maxKeep),
        )
        ..last = DateTime.tryParse(j['last'] as String? ?? '')
        ..skipped = j['skipped'] as int? ?? 0
        ..changed = j['changed'] != false
        ..changes = j['changes'] as int? ?? 0
        ..paused = j['paused'] == true
        ..problem = PlaceProblem.values.asNameMap()[j['problem']]
        ..current = j['current'] as String?
        ..undo.addAll({
          // The one date older versions kept.
          ?DateTime.tryParse(j['replaced'] as String? ?? '')?.toUtc(): null,
          for (final MapEntry(:key, :value)
              in ((j['undo'] as Map?) ?? const {}).entries)
            ?DateTime.tryParse('$key')?.toUtc(): value as String?,
        });

  /// The most checkpoints a place keeps.
  static const maxKeep = 12;

  /// How long a place may go without being reached before it counts as
  /// [PlaceState.failing].
  static const patience = Duration(days: 3);

  final String id;
  BackupWhere where;

  /// When it was added (or moved to another account or folder).
  DateTime since;

  /// What goes in besides scores, markings and setlists: recordings and
  /// practice tracks, app settings, pedal and MIDI bindings.
  bool audio;
  bool settings;
  bool bindings;

  /// Whether mobile data may be used.
  bool cellular;

  /// Saved to only when the user asks, not after each change. Older copies
  /// are then the backups before the latest, however close together.
  bool manual;

  /// Whether checkpoints are kept beside the latest copy: one of each
  /// [every], [keep] of them.
  bool older;
  CheckpointEvery every;
  int keep;

  /// When the last change was saved here; null until the first backup is
  /// done.
  DateTime? last;

  /// How many files belonged in the last save but couldn't be read.
  int skipped = 0;

  /// Something changed since the last save.
  bool changed = true;

  /// Goes up with each change noted. The app and its background backup each
  /// have the places in memory: a save under way in one tells by it that the
  /// other noted something since.
  int changes = 0;

  /// The copy made here last (its path, `BackupFolder.pathOf`); null when
  /// that isn't known.
  String? current;

  /// Each time the library was replaced lately (`LibraryReplaced`), and the
  /// copy that was [current] then: it stays for a while, so that can be
  /// undone. By its path, as the clock may have been wrong.
  final undo = <DateTime, String?>{};

  /// Stopped by the user; what was uploaded is kept.
  bool paused = false;
  PlaceProblem? problem;

  PlaceKind get kind => where.kind;

  /// Not on this device: it outlives it.
  bool get away => kind != PlaceKind.device;

  /// The checkpoints to keep, the latest copy aside.
  int get checkpoints => older ? keep : 0;

  /// How far apart checkpoints are; null when every backup is one.
  CheckpointEvery? get spacing => manual ? null : every;

  /// Days since the last save, or since it was added when there was none.
  int get daysWithout => DateTime.now().difference(last ?? since).inDays;

  PlaceState get state {
    if (paused) return PlaceState.paused;
    if (problem case final p?) {
      if (!p.passing) return PlaceState.failing;
      if (manual) return _byHand;
      // A drive that's unplugged most of the time is nothing to warn of.
      if (changed &&
          kind == PlaceKind.cloud &&
          DateTime.now().difference(last ?? since) > patience) {
        return PlaceState.failing;
      }
      if (!changed) return PlaceState.ok;
      return p == PlaceProblem.needsWifi ? PlaceState.wifi : PlaceState.offline;
    }
    if (manual) return _byHand;
    return last == null ? PlaceState.first : PlaceState.ok;
  }

  PlaceState get _byHand =>
      changed || last == null ? PlaceState.manual : PlaceState.ok;

  Map<String, Object?> toJson() => {
    'id': id,
    'where': whereToJson(where),
    'since': since.toIso8601String(),
    'audio': audio,
    'settings': settings,
    'bindings': bindings,
    'cellular': cellular,
    'manual': manual,
    'older': older,
    'every': every.name,
    'keep': keep,
    'last': ?last?.toIso8601String(),
    'skipped': skipped,
    'changed': changed,
    'changes': changes,
    'paused': paused,
    'problem': ?problem?.name,
    'current': ?current,
    if (undo.isNotEmpty)
      'undo': {for (final e in undo.entries) e.key.toIso8601String(): e.value},
  };
}
