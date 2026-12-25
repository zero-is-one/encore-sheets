import 'dart:convert';
import 'dart:typed_data';

import '../../../core/device_id.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/library_replaced.dart';
import '../../sync/cloud/sync_drive.dart';
import 'checkpoints.dart';
import 'library_pack.dart';

/// One file of a backup: where it goes in the library folder, and the
/// content (by hash) that belongs there.
typedef BackupFile = ({String path, String hash, int size});

/// One copy of a library: what it holds, and the device it's of.
class BackupCopy {
  const BackupCopy({
    required this.deviceId,
    required this.deviceName,
    required this.made,
    required this.scores,
    required this.setlists,
    required this.files,
    this.kept = false,
    this.parts = const {...BackupPart.values},
    this.audio = true,
    this.schema = 0,
  });

  /// Throws a [FormatException] when [bytes] aren't a backup's.
  factory BackupCopy.decode(List<int> bytes) {
    final Map<String, Object?> j;
    try {
      j = (jsonDecode(utf8.decode(bytes)) as Map).cast();
    } on Object {
      throw const FormatException('Not a backup');
    }
    if (j['format'] != _format && j['format'] != _formatBefore) {
      throw const FormatException('Not a backup');
    }
    return BackupCopy(
      deviceId: j['device'] as String? ?? '',
      deviceName: j['name'] as String? ?? '',
      made: DateTime.parse(j['made']! as String).toLocal(),
      scores: j['scores'] as int? ?? 0,
      setlists: j['setlists'] as int? ?? 0,
      kept: j['kept'] == true,
      parts: BackupContents.fromInfo(j),
      audio: j['audio'] != false,
      schema: j['schema'] as int? ?? 0,
      files: [
        for (final f in (j['files']! as List).cast<Map<Object?, Object?>>())
          (
            path: f['p']! as String,
            hash: f['h']! as String,
            size: f['s']! as int,
          ),
      ],
    );
  }

  static const _format = 'encore-backup-2';

  /// Before the library was packed ([LibraryPack]). Older versions of the
  /// app, which can't unpack it, pass over the new format.
  static const _formatBefore = 'encore-backup';

  final String deviceId;
  final String deviceName;
  final DateTime made;
  final int scores;
  final int setlists;

  /// The user asked for it: it stays until they delete it.
  final bool kept;

  /// The optional parts it holds (app settings, pedal and MIDI bindings).
  final Set<BackupPart> parts;

  /// Whether recordings and practice tracks are in it.
  final bool audio;

  /// The version of the library's database in it.
  final int schema;
  final List<BackupFile> files;

  /// Whether it's from a newer version of the app than this one can read.
  bool get tooNew => schema > LibraryDb.version;

  int get bytes => files.fold(0, (sum, f) => sum + f.size);

  /// The same copy as one the user keeps.
  BackupCopy keep(DateTime at) => _with(kept: true, made: at);

  BackupCopy _with({required bool kept, required DateTime made}) => BackupCopy(
    deviceId: deviceId,
    deviceName: deviceName,
    made: made,
    scores: scores,
    setlists: setlists,
    files: files,
    kept: kept,
    parts: parts,
    audio: audio,
    schema: schema,
  );

  /// Whether it holds just what [other] does.
  bool holdsSameAs(BackupCopy other) {
    if (audio != other.audio ||
        schema != other.schema ||
        files.length != other.files.length ||
        parts.length != other.parts.length ||
        !parts.containsAll(other.parts)) {
      return false;
    }
    final mine = {for (final f in files) f.path: f.hash};
    return other.files.every((f) => mine[f.path] == f.hash);
  }

  Uint8List encode() => utf8.encode(
    jsonEncode({
      'format': _format,
      'version': 1,
      'device': deviceId,
      'name': deviceName,
      'made': made.toUtc().toIso8601String(),
      'scores': scores,
      'setlists': setlists,
      'kept': kept,
      ...BackupContents.toInfo(parts),
      'audio': audio,
      'schema': schema,
      'files': [
        for (final f in files) {'p': f.path, 'h': f.hash, 's': f.size},
      ],
    }),
  );
}

/// What a place keeps of its older copies ([BackupFolder.prune]).
typedef KeepRule = ({
  CheckpointEvery? every,
  int keep,
  Map<DateTime, String?> undo,
});

/// The backups in one place, the same in a cloud folder as on a disk.
///
/// - `files/<hash>`: each file's content once, however many backups and
///   devices have it;
/// - `backups/<device id>/<when>.json`: one copy ([BackupCopy]), written
///   only after every file it names is there, so a copy that's listed is
///   whole. One the user keeps ends in `-kept.json`.
class BackupFolder {
  BackupFolder(this.drive, {this.shared = true, Map<String, BackupCopy>? read})
    : _known = read ?? {};

  final SyncDrive drive;

  /// Other devices may use it too, so a file nothing names yet may be
  /// part of a backup on its way.
  final bool shared;

  /// Whether another device's copies are in it: then it's [shared] whatever
  /// kind of place it is (Documents kept in step by OneDrive).
  bool get _hasOthers =>
      _paths().any((p) => !p.startsWith('$_backups${DeviceId.current}/'));

  /// The copies read before, by path: one never changes once written.
  final Map<String, BackupCopy> _known;

  /// The folder's name, in a cloud account or a folder the user chose.
  static const name = 'Encore Sheets Backup';

  /// How old an unused file must be to be deleted from a [shared] place:
  /// another device may still be uploading the backup that names it.
  static const grace = Duration(days: 7);

  static const _atOnce = 4;

  static const _files = 'files/';
  static const _backups = 'backups/';

  /// The folders everything is in.
  static const folders = ['files', 'backups'];

  /// What's in the folder, as of the last [open].
  final _items = <String, DriveItem>{};

  static String fileAt(String hash) => '$_files$hash';

  static final _file = RegExp(r'^files/[0-9a-f]{40}$');

  /// Whether [path] is a name this app gives a file. Any other isn't ours
  /// to delete: the user may keep files of their own beside the backups.
  static bool isOurs(String path) =>
      _file.hasMatch(path) || nameOf(path) != null;

  static String copyAt(String deviceId, DateTime made, {bool kept = false}) =>
      '$_backups$deviceId/'
      '${made.toUtc().toIso8601String().replaceAll(RegExp('[:.]'), '-')}'
      '${kept ? '-kept' : ''}.json';

  static String pathOf(BackupCopy c) =>
      copyAt(c.deviceId, c.made, kept: c.kept);

  /// When the copy at [path] was made, by its name, and whether it's one
  /// the user keeps; null when it isn't a name [copyAt] gives.
  static ({DateTime made, bool kept})? nameOf(String path) {
    final m = RegExp(
      r'^backups/([^/]+)/(\d{4}-\d\d-\d\dT\d\d)-(\d\d)-(\d\d)-(\d{3,6})Z(-kept)?\.json$',
    ).firstMatch(path);
    if (m == null) return null;
    final made = DateTime.tryParse('${m[2]}:${m[3]}:${m[4]}.${m[5]}Z');
    final kept = m[6] != null;
    return made != null && copyAt(m[1]!, made, kept: kept) == path
        ? (made: made, kept: kept)
        : null;
  }

  /// Lists the folder, made first if it isn't there.
  Future<void> open() async {
    await drive.prepare();
    await _list();
    _known.removeWhere((p, _) => !_items.containsKey(p));
  }

  Future<void> _list() async {
    final found = await drive.listAll();
    _items
      ..clear()
      ..addEntries([for (final i in found) MapEntry(i.path, i)]);
  }

  /// Whether [f]'s content is in the folder, whole.
  bool has(BackupFile f) => _items[fileAt(f.hash)]?.size == f.size;

  /// The content of a file was put in.
  void added(BackupFile f) {
    final at = fileAt(f.hash);
    _items[at] = DriveItem(path: at, size: f.size, modified: DateTime.now());
  }

  /// The paths of the copies (of [deviceId] alone, when given), newest
  /// first within each device.
  List<String> _paths([String? deviceId]) => [
    for (final p in _items.keys)
      if (p.startsWith(deviceId == null ? _backups : '$_backups$deviceId/') &&
          p.endsWith('.json'))
        p,
  ]..sort((a, b) => b.compareTo(a));

  /// The copies in the folder, newest first. Unreadable ones are left out.
  Future<List<BackupCopy>> list() async {
    final out = <BackupCopy>[];
    final paths = _paths();
    for (var i = 0; i < paths.length; i += _atOnce) {
      final some = paths.skip(i).take(_atOnce).map(_read);
      out.addAll((await Future.wait(some)).nonNulls);
    }
    return out..sort((a, b) => b.made.compareTo(a.made));
  }

  /// [deviceId]'s copy that's kept current; null when there's none. (One
  /// dated later than now isn't: the clock was ahead.)
  Future<BackupCopy?> latest(String deviceId) async {
    for (final p in _paths(deviceId)) {
      final name = nameOf(p);
      if (name == null || name.kept || name.made.isAfter(DateTime.now())) {
        continue;
      }
      return _read(p);
    }
    return null;
  }

  Future<BackupCopy?> _read(String path) async {
    if (_known[path] case final c?) return c;
    final found = await drive.read(path);
    if (found == null) return null;
    try {
      return _known[path] = BackupCopy.decode(found.bytes);
    } on Object {
      return null;
    }
  }

  /// Adds [copy], whose files are all there already.
  Future<void> add(BackupCopy copy) async {
    final path = pathOf(copy);
    final bytes = copy.encode();
    await drive.write(path, bytes);
    _items[path] = DriveItem(path: path, size: bytes.length);
    _known[path] = copy;
  }

  /// Deletes [deviceId]'s copies that [Checkpoints] doesn't keep (never
  /// one the user keeps, or whose name doesn't say when it was made), then
  /// the files nothing names any more. The last one from before each time the
  /// library was replaced stays for [LibraryReplaced.kept]: the one [undo]
  /// names, or the newest from before that date. So does [current] whatever
  /// its date: an older one made while the clock was ahead has a later one.
  /// And so do those the [others] saving here keep. With no copy to delete the
  /// files are only looked at when [sweep]: that takes a new listing.
  Future<void> prune(
    String deviceId, {
    required CheckpointEvery? every,
    required int keep,
    BackupCopy? current,
    Map<DateTime, String?> undo = const {},
    List<KeepRule> others = const [],
    Iterable<BackupFile> needed = const [],
    bool sweep = false,
    DateTime? now,
  }) async {
    final made = {
      for (final p in _paths(deviceId))
        if (nameOf(p) case (:final made, kept: false)) p: made,
    };
    final stay = {
      ...Checkpoints.keep(made.values, every: every, keep: keep),
      for (final o in others)
        ...Checkpoints.keep(made.values, every: o.every, keep: o.keep),
    };
    for (final MapEntry(key: at, value: copy) in <MapEntry<DateTime, String?>>[
      ...undo.entries,
      for (final o in others) ...o.undo.entries,
    ]) {
      if (!LibraryReplaced.recent(at, now: now)) continue;
      if (made[copy] case final t?) {
        stay.add(t);
        continue;
      }
      final before = made.values.where((t) => t.isBefore(at)).toList()..sort();
      if (before.isNotEmpty) stay.add(before.last);
    }
    await _remove(
      [
        for (final MapEntry(key: p, value: at) in made.entries)
          if (!stay.contains(at) && (current == null || p != pathOf(current)))
            p,
      ],
      needed: needed,
      sweep: sweep,
      now: now,
    );
  }

  /// Clears a full place as [prune] would after a save, but before it: the
  /// newest whole copy stays, whatever its date, and so do the files of the
  /// backup on its way ([needed]). Without a whole copy nothing goes. Files
  /// nothing names go also with no copy to delete: backups that never got to
  /// their end may have filled it. Whether anything did.
  Future<bool> makeRoom(
    String deviceId, {
    required CheckpointEvery? every,
    required int keep,
    required Iterable<BackupFile> needed,
    Map<DateTime, String?> undo = const {},
    List<KeepRule> others = const [],
  }) async {
    final now = DateTime.now();
    final paths = _paths(deviceId);
    BackupCopy? good;
    for (final p in [
      ...paths.where((p) => !(nameOf(p)?.made.isAfter(now) ?? true)),
      ...paths.where((p) => nameOf(p)?.made.isAfter(now) ?? false),
    ]) {
      final copy = await _read(p);
      if (copy == null || !copy.files.every(has)) continue;
      good = copy;
      break;
    }
    if (good == null) return false;
    final before = _items.length;
    await prune(
      deviceId,
      every: every,
      keep: keep,
      current: good,
      undo: undo,
      others: others,
      needed: needed,
      sweep: true,
    );
    return _items.length < before;
  }

  /// Deletes [copies], and the files only they had. Only in a folder just
  /// opened: files of a copy made since would seem to be nobody's.
  Future<void> remove(Iterable<BackupCopy> copies) => _remove([
    for (final c in copies)
      if (_items.containsKey(pathOf(c))) pathOf(c),
  ]);

  Future<void> _remove(
    List<String> paths, {
    Iterable<BackupFile> needed = const [],
    bool sweep = false,
    DateTime? now,
  }) async {
    if (paths.isEmpty && !sweep) return;
    // Read while they're still there, for what they alone had.
    final gone = <BackupFile>[
      for (final p in paths) ...?(await _read(p))?.files,
    ];
    for (final p in paths) {
      await drive.deleteAll(p);
      _items.remove(p);
      _known.remove(p);
    }
    // Listed again: another device may have added a copy since, naming files
    // that were nobody's. (A listing can be a moment behind: the copies known
    // stay, and the ones just deleted are gone.)
    final known = [..._paths()];
    await _list();
    paths.forEach(_items.remove);
    final used = {for (final f in needed) fileAt(f.hash)};
    for (final p in {...known, ..._paths()}) {
      final copy = await _read(p);
      // Any file may be its own, unless it's gone.
      if (copy == null) {
        if (_items.containsKey(p)) return;
        continue;
      }
      used.addAll([for (final f in copy.files) fileAt(f.hash)]);
    }
    // The library itself is this device's alone, and a new one comes with
    // every save: the old one needn't wait.
    final own = {
      for (final f in gone)
        if (LibraryPack.isLibrary(f.path)) fileAt(f.hash),
    };
    final waits = shared || _hasOthers;
    final before = (now ?? DateTime.now()).subtract(grace);
    for (final i in [..._items.values]) {
      if (!_file.hasMatch(i.path) || used.contains(i.path)) continue;
      // Without a date it can't be told from one just uploaded.
      if (waits &&
          !own.contains(i.path) &&
          !(i.modified?.isBefore(before) ?? false)) {
        continue;
      }
      await drive.deleteAll(i.path);
      _items.remove(i.path);
    }
  }

  /// How much room [copies] take together.
  static int sizeOf(Iterable<BackupCopy> copies) {
    final seen = <String>{};
    var size = 0;
    for (final c in copies) {
      for (final f in c.files) {
        if (seen.add(f.hash)) size += f.size;
      }
    }
    return size;
  }
}
