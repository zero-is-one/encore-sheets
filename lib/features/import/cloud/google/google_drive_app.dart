import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/known_problem.dart';
import '../../job/import_units.dart';

/// The Google Drive app on Android (android/…/DrivePicker.kt): whether
/// it's installed and enabled, and picking its files in Android's file
/// picker, opened in Drive.
class GoogleDriveApp {
  GoogleDriveApp._();

  static const _channel = MethodChannel('encore/google_drive_app');

  /// Whether the Drive app is installed and enabled: false until checked
  /// (the check starts on first read) and off Android.
  static final ValueNotifier<bool> installed = _Installed();

  /// Picks files, several at a time. The importable ones, copied to this
  /// device; null if cancelled. Throws [GoogleDriveAppUnavailable] when
  /// the picker can't be opened in Drive (use the usual one).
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

/// The file picker can't be opened in Google Drive.
class GoogleDriveAppUnavailable implements KnownProblem {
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
