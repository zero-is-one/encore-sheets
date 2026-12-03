import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'cloud_service.dart';

/// The cloud services the system file picker ("From Files") can already
/// open on this device, so the Import menu can say so.
class PickerServices {
  const PickerServices(this.services, {this.others = false});

  static const none = PickerServices({});

  /// Services seen in the picker, in [CloudService] order.
  final Set<CloudService> services;

  /// The picker may also show apps we can't see (iPad, Mac).
  final bool others;

  bool get isEmpty => services.isEmpty && !others;

  /// Found once per run (the answer only changes when apps are installed).
  static Future<PickerServices> get shared => _shared ??= detect();
  static Future<PickerServices>? _shared;

  static const _channel = MethodChannel('encore/document_providers');

  /// Android: the package of each app offering files to the picker.
  @visibleForTesting
  static const androidPackages = {
    'com.google.android.apps.docs': CloudService.googleDrive,
    'com.dropbox.android': CloudService.dropbox,
    'com.microsoft.skydrive': CloudService.oneDrive,
  };

  static Future<PickerServices> detect() async {
    try {
      if (Platform.isAndroid) {
        final packages =
            await _channel.invokeListMethod<String>('packages') ?? const [];
        return PickerServices({for (final p in packages) ?androidPackages[p]});
      }
      if (Platform.isWindows) return windows(Platform.environment);
      // Apple lists no File Provider apps; iCloud Drive is always there.
      if (Platform.isIOS || Platform.isMacOS) {
        return const PickerServices({CloudService.iCloudDrive}, others: true);
      }
    } on Object catch (e) {
      debugPrint('Could not list the file picker services: $e');
    }
    return none;
  }

  /// Windows: each sync app leaves a folder, a file or a variable behind.
  /// [exists] stands in for the file system (tests).
  @visibleForTesting
  static PickerServices windows(
    Map<String, String> env, {
    bool Function(String path)? exists,
  }) {
    final there =
        exists ??
        (String p) =>
            FileSystemEntity.typeSync(p) != FileSystemEntityType.notFound;
    final local = env['LOCALAPPDATA'] ?? '';
    final roaming = env['APPDATA'] ?? '';
    final home = env['USERPROFILE'] ?? '';
    bool any(List<String> paths) => paths.any((p) => p.isNotEmpty && there(p));
    final found = {
      if (local.isNotEmpty && any(['$local\\Google\\DriveFS']))
        CloudService.googleDrive,
      if (any([
        if (local.isNotEmpty) '$local\\Dropbox\\info.json',
        if (roaming.isNotEmpty) '$roaming\\Dropbox\\info.json',
      ]))
        CloudService.dropbox,
      if ((env['OneDrive'] ?? env['OneDriveConsumer'] ?? '').isNotEmpty)
        CloudService.oneDrive,
      if (home.isNotEmpty && any(['$home\\iCloudDrive']))
        CloudService.iCloudDrive,
    };
    return PickerServices({
      for (final s in CloudService.values)
        if (found.contains(s)) s,
    });
  }
}
