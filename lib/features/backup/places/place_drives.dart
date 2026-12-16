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
        return FolderDrive(
          chosen.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ==
                  BackupFolder.name
              ? chosen
              : Directory.fromUri(
                  Directory('${chosen.path}/').uri
                      .resolve(Uri.encodeComponent(BackupFolder.name)),
                ),
          inside: chosen,
        );
    }
  }

  /// Where this device's own backups are: [chosen], else Documents ›
  /// Encore Backups on a computer, the app's Backups folder on a tablet
  /// (in the Files app on iPad, in Android › data on Android).
  static Future<Directory> deviceFolder(String chosen) async {
    if (chosen.isNotEmpty) return Directory(chosen);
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
