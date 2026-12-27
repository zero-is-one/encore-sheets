import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/audio/audio_engine.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/models/setlist.dart';
import '../../core/storage/app_storage.dart';
import '../../core/window_mode.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/practice/audio_library.dart';
import 'score_window_link.dart';
import 'score_windows.dart';

/// A score window's side of its native window ("encore/score_window"):
/// tells it the score and page showing (`state`: its title, and what to
/// restore it to), keeps the window's library up to date with what the
/// main app saves, and lets go of its PDFs when the window closes
/// (`release`, which the native side awaits before shutting the engine
/// down: PDFium's worker would otherwise outlive the engine).
abstract final class ScoreWindowHost {
  static const _channel = MethodChannel('encore/score_window');

  static Timer? _poll;
  static AppLifecycleListener? _lifecycle;

  /// The window is closing: the app shows nothing, so every PDF is let go.
  static final released = ValueNotifier(false);

  /// How often the library is checked for the main app's saves.
  static const _every = Duration(seconds: 2);

  static void start() {
    WindowMode.onPage = report;
    _poll = Timer.periodic(_every, (_) => _look());
    _lifecycle = AppLifecycleListener(onResume: _look);
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'release') return release();
      throw MissingPluginException(call.method);
    });
  }

  static void _look() => unawaited(look());

  @visibleForTesting
  static Future<void> look() async {
    AudioLibrary.reloadIfChanged();
    final changed = await Library.reloadIfChanged();
    if (changed && !released.value) ScoreInk.readAgain();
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

  /// The main app is about to replace the library: lets go of it, and
  /// closes the window.
  static Future<void> close() async {
    await release();
    try {
      await _channel.invokeMethod<void>('close');
    } on Object catch (e) {
      debugPrint('Score window: could not close: $e');
    }
  }

  /// The window is closing: hands the main app what it hasn't yet, takes
  /// the reader down (closing its PDFs),
  /// stops PDFium's worker and closes the library, so nothing of this
  /// engine outlives it.
  static Future<void> release() async {
    stop();
    await ScoreWindowLink.handOver();
    final bye = ScoreWindowLink.stop();
    released.value = true;
    // The reader leaves on the next frame; its documents close with it.
    final binding = WidgetsBinding.instance;
    final gone = binding.endOfFrame;
    // A window that's gone from the screen gets no frames of its own.
    if (!binding.framesEnabled) binding.scheduleWarmUpFrame();
    await gone.timeout(const Duration(seconds: 1), onTimeout: () {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await AudioEngine.shared.close();
    try {
      await PdfrxEntryFunctions.instance.stopBackgroundWorker();
    } on Object catch (e) {
      debugPrint('Score window: could not stop the PDF worker: $e');
    }
    if (AppStorage.readOnly) {
      try {
        await Library.close();
      } on Object catch (e) {
        debugPrint('Score window: could not close the library: $e');
      }
      AppStorage.closeDatabase();
    }
    bye();
  }

  /// Tells the native window the [score] and 0-based [page] showing (no
  /// score: the window's score list). Read from a [setlist], the window
  /// comes back to that, at its [slot].
  static void report(Score? score, int page, {Setlist? setlist, int? slot}) =>
      unawaited(
        _send(
          score,
          page,
          setlist != null && setlist.uid.isNotEmpty
              ? setlistWindowUid(setlist, slot: slot)
              : score?.uid ?? '',
        ),
      );

  static Future<void> _send(Score? score, int page, String uid) async {
    try {
      await _channel.invokeMethod<void>('state', {
        'uid': uid,
        'title': score?.title ?? '',
        'page': '$page',
      });
    } on Object catch (e) {
      debugPrint('Score window: $e');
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
