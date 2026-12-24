import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../import/cloud/cloud_service.dart';
import '../../sync/cloud/sync_drive.dart';
import '../../sync/cloud/sync_drives.dart';
import '../cloud/icloud_drive.dart';
import 'backup_folder.dart';
import 'backup_place.dart';
import 'folder_drive.dart';

/// Reaches the places: which folder each kind of place is, and whether
/// there's more than mobile data to do it with.
abstract final class PlaceDrives {
  /// Stands in for the app's own backups folder (tests).
  @visibleForTesting
  static Directory? debugDeviceFolder;

  /// Whether a folder can be chosen to back up to. (Tablets and the
  /// sandboxed macOS app only reach the app's own folder.)
  static bool get canChooseFolder => Platform.isWindows || Platform.isLinux;

  /// Opens the backup folder of [where], not listed.
  static Future<SyncDrive> open(BackupWhere where) async {
    switch (where.kind) {
      case PlaceKind.cloud:
        final account = backupAccount(where.ref);
        if (account == null) throw const DriveError(DriveProblem.auth);
        return account.service == CloudService.iCloudDrive
            ? ICloudDrive()
            : openSyncDrive(account, path: '/${BackupFolder.name}');
      case PlaceKind.device:
        return FolderDrive(await deviceFolder(where.ref));
      case PlaceKind.folder:
        final chosen = Directory(where.ref);
        return FolderDrive(await _inChosen(chosen), inside: chosen);
    }
  }

  /// Whether backups to [a] and [b] go, or may go, in one folder.
  static Future<bool> same(BackupWhere a, BackupWhere b) async {
    if (a == b) return true;
    if (a.kind == PlaceKind.cloud || b.kind == PlaceKind.cloud) return false;
    final at = await _mayBe(a);
    return (await _mayBe(b)).any(at.contains);
  }

  /// The folders [where]'s backups may be in, without a look on the disk:
  /// a drive that isn't there now can be tomorrow.
  static Future<Set<String>> _mayBe(BackupWhere where) async {
    final chosen = where.ref.isEmpty
        ? await deviceFolder('')
        : Directory(where.ref);
    return {
      for (final d in [chosen, if (where.ref.isNotEmpty) _ownFolder(chosen)])
        _key(d),
    };
  }

  static String _key(Directory d) {
    final path = d.absolute.uri.normalizePath().toFilePath();
    return Platform.isWindows ? path.toLowerCase() : path;
  }

  /// The backups' folder in [chosen], or [chosen] itself when it is one.
  static Directory _ownFolder(Directory chosen) =>
      chosen.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ==
          BackupFolder.name
      ? chosen
      : Directory.fromUri(
          Directory('${chosen.path}/').uri
              .resolve(Uri.encodeComponent(BackupFolder.name)),
        );

  /// [chosen] itself when only it holds backups: this device's folder,
  /// copied to a USB drive, say. Else the backups' folder in it.
  static Future<Directory> _inChosen(Directory chosen) async {
    final own = _ownFolder(chosen);
    return !await _holdsBackups(own) && await _holdsBackups(chosen)
        ? chosen
        : own;
  }

  /// Whether [dir] holds backups itself, as chosen folders once did.
  static Future<bool> _holdsBackups(Directory dir) async {
    final copies = Directory('${dir.path}/backups');
    if (!copies.existsSync()) return false;
    String last(FileSystemEntity e) => e.path.split(RegExp(r'[/\\]')).last;
    await for (final device in copies.list()) {
      if (device is! Directory) continue;
      try {
        await for (final f in device.list()) {
          final path = 'backups/${last(device)}/${last(f)}';
          if (BackupFolder.nameOf(path) != null) return true;
        }
      } on PathAccessException {
        // Someone else's, not one of ours.
      }
    }
    return false;
  }

  /// Where this device's own backups are: in [chosen], else Documents ›
  /// Encore Backups on a computer, the app's Backups folder on a tablet
  /// (in the Files app on iPad, in Android › data on Android).
  static Future<Directory> deviceFolder(String chosen) async {
    if (chosen.isNotEmpty) {
      final dir = Directory(chosen);
      return await _holdsBackups(dir) ? dir : _ownFolder(dir);
    }
    if (debugDeviceFolder case final d?) return d;
    final sep = Platform.pathSeparator;
    if (Platform.isAndroid) {
      final base =
          await getExternalStorageDirectory() ??
          await getApplicationSupportDirectory();
      return Directory('${base.path}${sep}Backups');
    }
    final docs = await getApplicationDocumentsDirectory();
    return Directory(
      '${docs.path}$sep${Platform.isIOS ? 'Backups' : 'Encore Backups'}',
    );
  }

  /// Whether only mobile data is there to upload with.
  static Future<bool> onMobileData() async {
    try {
      return mobileOnly(await Connectivity().checkConnectivity());
    } on Object {
      return false;
    }
  }

  static bool mobileOnly(List<ConnectivityResult> r) =>
      r.contains(ConnectivityResult.mobile) &&
      !r.contains(ConnectivityResult.wifi) &&
      !r.contains(ConnectivityResult.ethernet);
}
