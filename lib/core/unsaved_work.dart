import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'storage/app_storage.dart';

/// Saves the work of the open screens that save only when they're done
/// (the setlist editor, a note being typed, Rearrange) before something
/// takes them away: a link, or the app closing.
///
/// Closing a desktop app sends no "hidden" or "paused" that arrives in
/// time, so there the native side holds the close and asks first
/// ("encore/app_exit": `closing`), for a few seconds at most.
abstract final class UnsavedWork {
  /// Each saves its screen's work: null when that's done at once (or
  /// there's none), else a future of whether it could be saved.
  static final List<Future<bool>? Function()> savers = [];

  static const _channel = MethodChannel('encore/app_exit');

  /// Runs the [savers]. Null when nothing has to be waited for; else done
  /// with whether everything could be saved.
  static Future<bool>? save() {
    final waits = [
      for (final s in [...savers]) ?s(),
    ];
    if (waits.isEmpty) return null;
    return Future.wait(waits).then((all) => !all.contains(false));
  }

  /// The app is closing: saves everything there is.
  static Future<void> saveAll() async {
    try {
      await save();
    } on Object catch (e) {
      debugPrint('Closing: could not save all open work: $e');
    }
    await AppStorage.flush();
  }

  /// Has the native side ask before the app closes, where it needs to.
  static Future<void> saveOnExit() async {
    if (!Platform.isWindows && !Platform.isMacOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'closing') return saveAll();
      throw MissingPluginException(call.method);
    });
    try {
      await _channel.invokeMethod<void>('ready');
    } on Object catch (e) {
      debugPrint('Closing: $e');
    }
  }
}
