import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../reader/settings/app_prefs.dart';
import 'face_gestures.dart';
import 'face_source.dart';
import 'mlkit_face_source.dart';

/// Hands-free page turns: while someone is [attach]ed (an open reader, the
/// Face gestures page), [FaceTurns.on] is set and the app is in front, it
/// watches the front camera and sends a [FaceStep] on [steps] for each
/// gesture. Does nothing where face detection isn't available ([supported]).
class FaceTurner extends ChangeNotifier {
  FaceTurner({FaceSource Function()? source, bool? supported, FaceTurns? prefs})
    : _makeSource = source ?? MlKitFaceSource.new,
      supported = supported ?? _mobile,
      prefs = prefs ?? FaceTurns.shared;

  static FaceTurner shared = FaceTurner();

  /// ML Kit runs on Android and iOS only.
  static bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final FaceSource Function() _makeSource;
  final bool supported;
  final FaceTurns prefs;

  final _steps = StreamController<FaceStep>.broadcast();
  final _decider = FaceGestureDecider();
  final _clock = Stopwatch()..start();
  FaceSource? _source;
  AppLifecycleListener? _lifecycle;
  int _users = 0;
  bool _foreground = true;
  FaceMode? _mode;
  Future<void> _work = Future.value();

  /// Page steps, one per gesture.
  Stream<FaceStep> get steps => _steps.stream;

  /// The camera is on and frames are coming in.
  bool running = false;

  /// Why the camera last failed to start, until it starts again.
  FaceSourceError? error;

  /// The last processed frame (null before the first).
  FaceMeasurement? last;

  /// The last step sent, for the settings page to show.
  FaceStep? lastStep;

  bool get seesFace => last?.hasFace ?? false;

  /// The current frame's gesture strength, 0–1 (see [gestureStrength]).
  double get level => (_decider.strength ?? 0).abs();

  bool get _wanted => supported && _users > 0 && prefs.on && _foreground;

  /// Something that wants page turns (or the live readout) appeared.
  void attach() {
    if (_users++ == 0) {
      prefs.addListener(_sync);
      _lifecycle = AppLifecycleListener(
        onHide: () => _setForeground(false),
        onShow: () => _setForeground(true),
      );
    }
    _sync();
  }

  void detach() {
    if (_users == 0) return;
    if (--_users == 0) {
      prefs.removeListener(_sync);
      _lifecycle?.dispose();
      _lifecycle = null;
      _foreground = true;
    }
    _sync();
  }

  void _setForeground(bool value) {
    _foreground = value;
    _sync();
  }

  /// Turns face gestures on, which opens the camera (and, the first time,
  /// the permission prompt). Turns them back off if access is refused.
  Future<void> enable() async {
    error = null;
    prefs.update(() => prefs.on = true);
    await _work;
  }

  void disable() => prefs.update(() => prefs.on = false);

  /// Starts or stops the camera to match [_wanted], one change at a time.
  void _sync() {
    if (_mode != prefs.mode) {
      _mode = prefs.mode;
      _decider.reset();
    }
    _work = _work.then((_) => _apply());
  }

  Future<void> _apply() async {
    if (_wanted == running) return;
    if (!_wanted) {
      running = false;
      last = null;
      _decider.reset();
      final source = _source;
      _source = null;
      notifyListeners();
      await source?.stop();
      return;
    }
    final source = _source = _makeSource();
    try {
      await source.start(_onFrame);
      running = true;
      error = null;
    } on FaceSourceException catch (e) {
      _source = null;
      error = e.error;
      // No camera to use: the switch goes back off.
      if (e.error != FaceSourceError.failed) {
        prefs.update(() => prefs.on = false);
      }
    } on Object {
      _source = null;
      error = FaceSourceError.failed;
    }
    notifyListeners();
    // Turned off or sent to the background while the camera opened.
    if (running && !_wanted) await _apply();
  }

  void _onFrame(FaceMeasurement m) {
    if (!running) return;
    last = m;
    final step = _decider.feed(
      m,
      _clock.elapsed,
      mode: prefs.mode,
      threshold: prefs.threshold,
      reverse: prefs.reverse,
    );
    if (step != null) {
      lastStep = step;
      _steps.add(step);
    }
    notifyListeners();
  }
}
