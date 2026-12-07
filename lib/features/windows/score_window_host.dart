import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/storage/app_storage.dart';
import '../../core/window_mode.dart';

/// A score window's side of its native window ("encore/score_window"):
/// tells it the score and page showing (`state`: its title, and what to
/// restore it to), keeps the window's library up to date with what the
/// main app saves, and lets go of its PDFs when the window closes
/// (`release`, which the native side awaits before shutting the engine
/// down: PDFium's worker would otherwise outlive the engine).
abstract final class ScoreWindowHost {
  static const _channel = MethodChannel('encore/score_window');

  static Timer? _poll;
  static DateTime? _seen;
  static AppLifecycleListener? _lifecycle;

  /// The window is closing: the app shows nothing, so every PDF is let go.
  static final released = ValueNotifier(false);

  /// How often the library file is checked for the main app's saves.
  static const _every = Duration(seconds: 2);

  static void start() {
    WindowMode.onPage = report;
    _seen = _modified();
    _poll = Timer.periodic(_every, (_) => reloadIfChanged());
    _lifecycle = AppLifecycleListener(onResume: reloadIfChanged);
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'release') return release();
      throw MissingPluginException(call.method);
    });
  }

  @visibleForTesting
  static void stop() {
    _poll?.cancel();
    _poll = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    WindowMode.onPage = null;
    _channel.setMethodCallHandler(null);
  }

  /// The window is closing: takes the reader down (closing its PDFs) and
  /// stops PDFium's worker, so nothing of this engine outlives it.
  static Future<void> release() async {
    stop();
    released.value = true;
    // The reader leaves on the next frame; its documents close with it.
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    try {
      await PdfrxEntryFunctions.instance.stopBackgroundWorker();
    } on Object catch (e) {
      debugPrint('Score window: could not stop the PDF worker: $e');
    }
  }

  /// Tells the native window the [score] and 0-based [page] showing (no
  /// score: the window's score list).
  static void report(Score? score, int page) => unawaited(_send(score, page));

  static Future<void> _send(Score? score, int page) async {
    try {
      await _channel.invokeMethod<void>('state', {
        'uid': score?.uid ?? '',
        'title': score?.title ?? '',
        'page': '$page',
      });
    } on Object catch (e) {
      debugPrint('Score window: $e');
    }
  }

  static DateTime? _modified() {
    if (!AppStorage.persistent) return null;
    try {
      final f = AppStorage.file('library.json');
      return f.existsSync() ? f.lastModifiedSync() : null;
    } on Object {
      return null;
    }
  }

  /// Takes the library the main app saved, if it changed since last read.
  static void reloadIfChanged() {
    final now = _modified();
    if (now == null || now == _seen) return;
    _seen = now;
    final json = AppStorage.read('library');
    if (json == null) return;
    try {
      Library.shared.adopt(Library.fromJson(json));
    } on Object catch (e) {
      debugPrint('Score window: could not reload the library: $e');
    }
  }
}

/// What a score window was opened with: the entrypoint's arguments, the
/// score's uid and 0-based page ('' for none: the score list, or where the
/// score was left).
({String? uid, int? page}) parseScoreWindowArgs(List<String> args) {
  final uid = args.isNotEmpty ? args[0].trim() : '';
  final page = args.length > 1 ? int.tryParse(args[1]) : null;
  return (
    uid: uid.isEmpty ? null : uid,
    page: page == null || page < 0 ? null : page,
  );
}
