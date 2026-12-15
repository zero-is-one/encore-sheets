import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_service.dart';
import '../../sync/cloud/sync_drive.dart';

/// Backups in the iCloud of the device's own Apple account (iPad, Mac).
/// Off unless the build asks for it with `ENCORE_ICLOUD=true`, as the app
/// must be signed for it: see docs/icloud-backup.md.
abstract final class ICloud {
  static const channel = MethodChannel('encore/icloud');
  static const _built = bool.fromEnvironment('ENCORE_ICLOUD');

  /// Whether iCloud can be chosen for backups here.
  static bool get offered =>
      debugOffered ??
      (_built &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS));

  /// Stands in for the build's setting (tests).
  @visibleForTesting
  static bool? debugOffered;

  /// Not one of [CloudAccounts]: there's nothing to sign in to, and scores
  /// can't be browsed in it.
  static const account = CloudAccount(
    id: 'icloud',
    service: CloudService.iCloudDrive,
    name: '',
  );

  /// An Apple account is signed in, with iCloud Drive on for the app.
  static Future<bool> signedIn() async {
    try {
      return await channel.invokeMethod<bool>('signedIn') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// The account with [id] that backups go to: iCloud, or a connected one.
CloudAccount? backupAccount(String id) => id == ICloud.account.id
    ? (ICloud.offered ? ICloud.account : null)
    : CloudAccounts.shared.byId(id);

/// The app's private iCloud folder (`ICloudFolder.swift`). The system
/// uploads what's put in it in its own time, so a few files are handed
/// over at once, and a backup's own file only after all it names are
/// known to be in iCloud.
class ICloudDrive extends SyncDrive {
  static const _filesFolder = 'files/';

  /// Files handed over and not yet known to be in iCloud, oldest first,
  /// with their sizes.
  final _waiting = <String, int>{};

  /// Handed over at once: more would fill the device with second copies.
  static const _atOnce = 8;

  /// The last listing.
  Map<String, DriveItem> _items = const {};

  /// How long a file of [bytes] may take before it counts as offline:
  /// two minutes, and time for a slow connection.
  static int _patience(int bytes) => 120 + bytes ~/ 50000;

  static Future<T?> _call<T>(
    String method, [
    Map<String, Object?>? args,
  ]) async {
    try {
      return await ICloud.channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      throw const DriveError(DriveProblem.auth);
    } on PlatformException catch (e) {
      throw DriveError(switch (e.code) {
        'signedOut' => DriveProblem.auth,
        'full' => DriveProblem.full,
        'offline' => DriveProblem.unreachable,
        _ => DriveProblem.status,
      }, detail: '$method: ${e.code} ${e.message ?? ''}');
    }
  }

  @override
  Future<bool> prepare() async {
    await _call<void>('prepare');
    return false;
  }

  @override
  Future<List<DriveItem>> listAll() async {
    final found = await _call<List<Object?>>('list') ?? const [];
    final items = <String, DriveItem>{};
    for (final i in found.cast<Map<Object?, Object?>>()) {
      final item = DriveItem(
        path: i['path']! as String,
        size: i['size']! as int,
        modified: DateTime.fromMillisecondsSinceEpoch(i['modified']! as int),
      );
      items[item.path] = item;
      // Left by a backup that was stopped: not safe until it's uploaded.
      if (i['uploaded'] != true) _waiting[item.path] = item.size;
    }
    _items = items;
    return [...items.values];
  }

  @override
  Future<DriveItem?> stat(String path) async {
    await listAll();
    return _items[path];
  }

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) async {
    if (!_items.containsKey(path) && await stat(path) == null) return null;
    final dir = await Directory.systemTemp.createTemp('encore_icloud');
    try {
      final to = File('${dir.path}/file');
      await download(path, to);
      return (bytes: await to.readAsBytes(), rev: '');
    } finally {
      await dir.delete(recursive: true);
    }
  }

  @override
  Future<void> download(String path, File dest) => _call<void>('get', {
    'path': path,
    'to': dest.absolute.path,
    'seconds': _patience(_items[path]?.size ?? 50000000),
  });

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) async {
    // Only backups use it, and they never write over another's file.
    if (ifRev != null) throw UnsupportedError('iCloud has no revisions');
    final dir = await Directory.systemTemp.createTemp('encore_icloud');
    try {
      final from = File('${dir.path}/file');
      await from.writeAsBytes(bytes, flush: true);
      return await upload(path, from);
    } finally {
      await dir.delete(recursive: true);
    }
  }

  @override
  Future<String> upload(String path, File source) async {
    final content = path.startsWith(_filesFolder);
    // A backup is listed only once everything it names is in iCloud.
    await _uploaded(content ? _atOnce - 1 : 0);
    final size = source.lengthSync();
    await _call<void>('put', {'path': path, 'from': source.absolute.path});
    _waiting[path] = size;
    if (!content) await _uploaded(0);
    return '';
  }

  /// Waits until no more than [left] files are still to be uploaded.
  Future<void> _uploaded(int left) async {
    while (_waiting.length > left) {
      final MapEntry(key: path, value: size) = _waiting.entries.first;
      await _call<void>('waitUploaded', {
        'path': path,
        'seconds': _patience(size),
      });
      _waiting.remove(path);
    }
  }

  @override
  Future<void> delete(String path) async {
    _waiting.remove(path);
    await _call<void>('delete', {'path': path});
  }

  @override
  Future<void> move(String from, String to) =>
      throw UnsupportedError('Backups never move files');
}
