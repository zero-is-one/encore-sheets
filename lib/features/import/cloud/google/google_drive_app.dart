import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../job/import_units.dart';

/// The Google Drive app on Android (android/…/DrivePicker.kt): whether
/// it's installed and enabled, and its own file picker, which opens in
/// Drive (Android's standard picker can't be told to).
class GoogleDriveApp {
  GoogleDriveApp._();

  static const _channel = MethodChannel('encore/google_drive_app');

  /// Whether the Drive app is installed and enabled: false until checked
  /// (the check starts on first read) and off Android.
  static final ValueNotifier<bool> installed = _Installed();

  /// Picks files in Drive's picker. The importable ones, copied to this
  /// device; null if cancelled. Throws [GoogleDriveAppUnavailable] when
  /// this Drive has no picker for other apps (use the standard one).
  static Future<List<XFile>?> pick() async {
    try {
      final paths = await _channel.invokeListMethod<String>('pick');
      if (paths == null) return null;
      return [
        for (final p in paths)
          if (ImportKind.importable.contains(extensionOf(p))) XFile(p),
      ];
    } on PlatformException catch (e) {
      if (e.code == 'unavailable') throw const GoogleDriveAppUnavailable();
      rethrow;
    } on MissingPluginException {
      throw const GoogleDriveAppUnavailable();
    }
  }
}

/// This Google Drive app has no file picker for other apps.
class GoogleDriveAppUnavailable implements Exception {
  const GoogleDriveAppUnavailable();
}

class _Installed extends ValueNotifier<bool> {
  _Installed() : super(false);

  bool _checked = false;

  @override
  bool get value {
    if (!_checked) {
      _checked = true;
      unawaited(_check());
    }
    return super.value;
  }

  Future<void> _check() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final yes = await GoogleDriveApp._channel.invokeMethod<bool>('installed');
      super.value = yes ?? false;
    } on Object {
      // No channel (tests, other platforms): not installed.
    }
  }

  @override
  set value(bool v) {
    _checked = true;
    super.value = v;
  }
}
