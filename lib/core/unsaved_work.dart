import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'storage/app_storage.dart';
import 'storage/save_trouble.dart';

/// Saves the work of the open screens that save only when they're done
/// (the setlist editor, a note being typed, Rearrange) before something
/// takes them away: a link, or the app closing.
///
/// Closing a desktop app sends no "hidden" or "paused" that arrives in
/// time, so there the native side holds the close (or the end of the
/// Windows session) and asks first ("encore/app_exit": `closing`), for a few
/// seconds at most. The app stays open if not everything could be saved
/// ([onNotSaved]), until it's saved or closed anyway ([close]).
abstract final class UnsavedWork {
  /// Each saves its screen's work: null when that's done at once (or
  /// there's none), else a future of whether it could be saved.
  static final List<Future<bool>? Function()> savers = [];

  /// Each ends what only the app closing ends (a take being recorded): a
  /// link may leave the reader as it is, so [save] doesn't run these. Null
  /// when there's nothing to wait for.
  static final List<Future<void>? Function()> closers = [];

  /// Asks what to do when the app was to close and couldn't save; whether
  /// it could ask (else the app closes all the same).
  static bool Function()? onNotSaved;

  /// How long [trySaving] waits: less than the native side does for an
  /// answer (10 seconds), after which it closes the app.
  @visibleForTesting
  static Duration wait = const Duration(seconds: 8);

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

  /// The app is closing: saves everything there is. Whether it could.
  static Future<bool> saveAll() async {
    var saved = true;
    try {
      final saving = save();
      await Future.wait<void>([
        for (final c in [...closers]) ?c(),
        ?saving,
      ]);
      saved = await saving ?? true;
    } on Object catch (e) {
      debugPrint('Closing: could not save all open work: $e');
      saved = false;
    }
    await AppStorage.flush();
    return saved && !SaveTrouble.shared.unsaved;
  }

  /// [saveAll], for a while at most: false too when it fails or hangs.
  static Future<bool> trySaving() async {
    try {
      return await saveAll().timeout(wait, onTimeout: () => false);
    } on Object catch (e) {
      debugPrint('Closing: could not save: $e');
      return false;
    }
  }

  /// Counts the times the user chose to stay in the app ([stay]).
  static int _stayed = 0;

  /// The user stays in the app: a save still under way to close it doesn't
  /// any more, once done.
  static void stay() => _stayed++;

  /// The native side is to close the app: whether it may.
  @visibleForTesting
  static Future<bool> closing() async {
    final stayed = _stayed;
    final saved = await trySaving();
    if (stayed != _stayed) return false;
    return saved || !(onNotSaved?.call() ?? false);
  }

  /// Tries saving again, and closes the app if that worked.
  static Future<void> retry() async {
    final stayed = _stayed;
    if (await trySaving() && stayed == _stayed) await close();
  }

  /// Closes the app as it is, asking and saving nothing any more.
  static Future<void> close() => _channel.invokeMethod<void>('close');

  /// Has the native side ask before the app closes, where it needs to.
  static Future<void> saveOnExit() async {
    if (!Platform.isWindows && !Platform.isMacOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'closing') return closing();
      throw MissingPluginException(call.method);
    });
    try {
      await _channel.invokeMethod<void>('ready');
    } on Object catch (e) {
      debugPrint('Closing: $e');
    }
  }
}
