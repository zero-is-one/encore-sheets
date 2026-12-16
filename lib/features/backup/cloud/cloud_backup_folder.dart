import 'dart:convert';
import 'dart:typed_data';

import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../sync/cloud/sync_drive.dart';
import 'cloud_backup_retention.dart';

/// One file of a cloud backup: where it goes in the library folder, and
/// the content (by hash) that belongs there.
typedef BackupFile = ({String path, String hash, int size});

/// A cloud backup: what it holds, and the device it's of.
class CloudBackupInfo {
  const CloudBackupInfo({
    required this.deviceId,
    required this.deviceName,
    required this.made,
    required this.scores,
    required this.setlists,
    required this.files,
    this.parts = const {...BackupPart.values},
    this.audio = true,
    this.schema = 0,
  });

  /// Throws a [FormatException] when [bytes] aren't a cloud backup.
  factory CloudBackupInfo.decode(List<int> bytes) {
    final Map<String, Object?> j;
    try {
      j = (jsonDecode(utf8.decode(bytes)) as Map).cast();
    } on Object {
      throw const FormatException('Not a cloud backup');
    }
    if (j['format'] != _format) {
      throw const FormatException('Not a cloud backup');
    }
    return CloudBackupInfo(
      deviceId: j['device'] as String? ?? '',
      deviceName: j['name'] as String? ?? '',
      made: DateTime.parse(j['made']! as String).toLocal(),
      scores: j['scores'] as int? ?? 0,
      setlists: j['setlists'] as int? ?? 0,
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

  static const _format = 'encore-cloud-backup';

  final String deviceId;
  final String deviceName;
  final DateTime made;
  final int scores;
  final int setlists;

  /// The optional parts it holds (app settings, pedal and MIDI bindings).
  final Set<BackupPart> parts;

  /// Whether recordings and practice tracks are in it.
  final bool audio;

  /// The version of the library's database in it.
  final int schema;
  final List<BackupFile> files;

  int get bytes => files.fold(0, (sum, f) => sum + f.size);

  Uint8List encode() => utf8.encode(
    jsonEncode({
      'format': _format,
      'version': 1,
      'device': deviceId,
      'name': deviceName,
      'made': made.toUtc().toIso8601String(),
      'scores': scores,
      'setlists': setlists,
      ...BackupContents.toInfo(parts),
      'audio': audio,
      'schema': schema,
      'files': [
        for (final f in files) {'p': f.path, 'h': f.hash, 's': f.size},
      ],
    }),
  );
}

/// The backups in one cloud folder.
///
/// - `files/<hash>`: each file's content once, however many backups and
///   devices have it;
/// - `backups/<device id>/<when>.json`: one backup ([CloudBackupInfo]),
///   written only after every file it names is there, so a backup that's
///   listed is whole.
class CloudBackupFolder {
  CloudBackupFolder(this.drive);

  final SyncDrive drive;

  /// The folder, at the top of the user's cloud storage.
  static const path = '/Encore Sheets Backup';

  /// How old an unused file must be to be deleted: another device may
  /// still be uploading the backup that names it.
  static const grace = Duration(days: 7);

  static const _atOnce = 4;

  static const _files = 'files/';
  static const _backups = 'backups/';

  /// What's in the folder, as of the last [open].
  final _items = <String, DriveItem>{};

  static String fileAt(String hash) => '$_files$hash';

  static String backupAt(String deviceId, DateTime made) =>
      '$_backups$deviceId/'
      '${made.toUtc().toIso8601String().replaceAll(RegExp('[:.]'), '-')}.json';

  /// When the backup at [path] was made, by its name; null when it isn't
  /// one that [backupAt] gives.
  static DateTime? madeAt(String path) {
    final m = RegExp(
      r'^backups/([^/]+)/(\d{4}-\d\d-\d\dT\d\d)-(\d\d)-(\d\d)-(\d{3,6})Z\.json$',
    ).firstMatch(path);
    if (m == null) return null;
    final made = DateTime.tryParse('${m[2]}:${m[3]}:${m[4]}.${m[5]}Z');
    return made != null && backupAt(m[1]!, made) == path ? made : null;
  }

  /// Lists the folder, made first if it isn't there.
  Future<void> open() async {
    await drive.prepare();
    _items
      ..clear()
      ..addEntries([
        for (final i in await drive.listAll()) MapEntry(i.path, i),
      ]);
  }

  /// Whether [f]'s content is in the folder, whole.
  bool has(BackupFile f) => _items[fileAt(f.hash)]?.size == f.size;

  /// The paths of the backups (of [deviceId] alone, when given), newest
  /// first within each device.
  List<String> _paths([String? deviceId]) => [
    for (final p in _items.keys)
      if (p.startsWith(deviceId == null ? _backups : '$_backups$deviceId/') &&
          p.endsWith('.json'))
        p,
  ]..sort((a, b) => b.compareTo(a));

  /// The backups in the folder, newest first. Unreadable ones are left
  /// out.
  Future<List<CloudBackupInfo>> list() async {
    final out = <CloudBackupInfo>[];
    final paths = _paths();
    // A few at once: each device can have [CloudBackupRetention.most].
    for (var i = 0; i < paths.length; i += _atOnce) {
      final some = paths.skip(i).take(_atOnce).map(_read);
      out.addAll((await Future.wait(some)).nonNulls);
    }
    return out..sort((a, b) => b.made.compareTo(a.made));
  }

  Future<CloudBackupInfo?> _read(String path) async {
    final found = await drive.read(path);
    if (found == null) return null;
    try {
      return CloudBackupInfo.decode(found.bytes);
    } on Object {
      return null;
    }
  }

  /// Adds [info], whose files are all there already.
  Future<void> add(CloudBackupInfo info) async {
    final path = backupAt(info.deviceId, info.made);
    final bytes = info.encode();
    await drive.write(path, bytes);
    _items[path] = DriveItem(path: path, size: bytes.length);
  }

  /// Deletes [deviceId]'s backups that [CloudBackupRetention] doesn't keep
  /// (never one whose name doesn't say when it was made), then the files no
  /// backup of any device names any more. Leaves the files alone when a
  /// backup can't be read, as they may be its own.
  Future<void> prune(String deviceId, {DateTime? now}) async {
    final made = {for (final p in _paths(deviceId)) p: ?madeAt(p)};
    final kept = CloudBackupRetention.keep(made.values);
    final old = [
      for (final MapEntry(key: p, value: at) in made.entries)
        if (!kept.contains(at)) p,
    ];
    if (old.isEmpty) return;
    for (final p in old) {
      await drive.delete(p);
      _items.remove(p);
    }
    final used = <String>{};
    for (final p in _paths()) {
      final info = await _read(p);
      if (info == null) return;
      used.addAll([for (final f in info.files) fileAt(f.hash)]);
    }
    final before = (now ?? DateTime.now()).subtract(grace);
    for (final i in [..._items.values]) {
      if (!i.path.startsWith(_files) || used.contains(i.path)) continue;
      // Without a date it can't be told from one just uploaded.
      if (!(i.modified?.isBefore(before) ?? false)) continue;
      await drive.delete(i.path);
      _items.remove(i.path);
    }
  }

  /// Whether [info] is from a newer version of the app than this one can
  /// read.
  static bool tooNew(CloudBackupInfo info) => info.schema > LibraryDb.version;
}
