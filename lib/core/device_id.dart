import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

import 'models/item_uid.dart';
import 'storage/app_storage.dart';

/// This device's permanent id (`device.json`), made once: other devices
/// tell it apart by this, whatever it's called. It must not travel to
/// another device in the system's own backup: Android leaves the file out
/// (res/xml/backup_rules.xml), an iPad notices it's another one ([load]).
abstract final class DeviceId {
  static String? _id;

  static String get current {
    if (_id case final id?) return id;
    final saved = AppStorage.read('device')?['id'] as String?;
    if (saved != null && saved.isNotEmpty) return _id = saved;
    final id = newUid();
    AppStorage.write('device', {'id': id});
    return _id = id;
  }

  /// Checks that the id is this device's own. Call at startup, before
  /// anything uses [current].
  static Future<void> load() async {
    if (!Platform.isIOS) return;
    settle((await DeviceInfoPlugin().iosInfo).identifierForVendor);
  }

  /// [hardware] is what the system calls this device: with another one
  /// saved beside the id, the id was restored from another device's backup,
  /// and this one gets its own. An id saved without one is kept.
  @visibleForTesting
  static void settle(String? hardware) {
    if (hardware == null || hardware.isEmpty) return;
    final saved = AppStorage.read('device')?['hardware'] as String?;
    if (saved == hardware) return;
    final id = saved == null ? current : newUid();
    AppStorage.write('device', {'id': id, 'hardware': hardware});
    _id = id;
  }

  /// Reads the id again (tests).
  @visibleForTesting
  static void forget() => _id = null;
}
