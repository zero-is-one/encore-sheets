import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../reader/settings/app_prefs.dart';
import 'face_gesture.dart';
import 'face_gestures.dart';
import 'face_settings.dart';
import 'face_source.dart';
import 'mediapipe_face_source.dart';

/// Runs the camera for face gestures and turns what it sees into reader
/// actions. Two kinds of users attach:
///
/// - the reader ([attachReader]): the camera runs while face gestures are
///   on, some gesture has an action and the reader isn't [readerPaused]
///   (marking up); each recognized gesture sends its action on [actions];
/// - the Face gestures panel ([attachPanel]): the camera runs whenever face
///   gestures are on, and gestures are only shown ([recognized]), never run.
///
/// Something else that needs a camera (scanning) holds this one off for as
/// long as it does ([hold]).
///
/// Nothing runs in the background or where face detection isn't available
/// ([supported]).
class FaceTurner extends ChangeNotifier {
  FaceTurner({
    FaceSource Function()? source,
    bool? supported,
    FaceSettings? settings,
  }) : _makeSource = source ?? MediaPipeFaceSource.new,
       supported = supported ?? _mobile,
       settings = settings ?? FaceSettings.shared;

  static FaceTurner shared = FaceTurner();

  /// MediaPipe and the camera stream run on Android and iOS here.
  static bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final FaceSource Function() _makeSource;
  final bool supported;
  final FaceSettings settings;

  final _actions = StreamController<ReaderAction>.broadcast();
  final _decider = FaceGestureDecider();
  final _clock = Stopwatch()..start();
  FaceSource? _source;
  FaceCameraConfig? _config;
  AppLifecycleListener? _lifecycle;
  int _readers = 0;
  int _panels = 0;
  int _holds = 0;
  bool _paused = false;
  bool _foreground = true;
  Future<void> _work = Future.value();

  /// The actions of recognized gestures, while no panel is open.
  Stream<ReaderAction> get actions => _actions.stream;

  /// The camera is on and frames are coming in.
  bool running = false;

  /// Why the camera last failed to start, until it starts again.
  FaceSourceError? error;

  /// The last processed frame (null before the first).
  FaceMeasurement? last;

  /// The last recognized gesture, and a count that goes up with each one
  /// (so the same gesture twice still shows again).
  FaceGesture? recognized;
  int recognizedCount = 0;

  bool get seesFace => last?.hasFace ?? false;

  /// The resting head has been learned.
  bool get centered => _decider.centered;

  /// How far, 0–1, the current frame is into [g].
  double strength(FaceGesture g) => _decider.strength(g);

  /// The live camera image, mirrored, while [running].
  Widget? preview() => running ? _source?.preview() : null;

  /// The reader is marking up: the camera stops for it.
  bool get readerPaused => _paused;
  set readerPaused(bool value) {
    if (_paused == value) return;
    _paused = value;
    _sync();
  }

  /// Closes the camera, and keeps it closed until [release] is called as
  /// often. Completes once it's closed.
  Future<void> hold() {
    _holds++;
    _sync();
    return _work;
  }

  void release() {
    if (_holds == 0) return;
    _holds--;
    _sync();
  }

  bool get _wanted =>
      supported &&
      _holds == 0 &&
      _foreground &&
      settings.on &&
      (_panels > 0 || (_readers > 0 && !_paused && settings.anyAction));

  void attachReader() => _attach(() => _readers++);
  void detachReader() => _detach(() => _readers--, _readers);
  void attachPanel() => _attach(() => _panels++);
  void detachPanel() => _detach(() => _panels--, _panels);

  void _attach(VoidCallback count) {
    if (_readers + _panels == 0) {
      settings.addListener(_sync);
      _lifecycle = AppLifecycleListener(
        onHide: () => _setForeground(false),
        onShow: () => _setForeground(true),
      );
    }
    count();
    _sync();
  }

  void _detach(VoidCallback count, int current) {
    if (current == 0) return;
    count();
    if (_readers + _panels == 0) {
      settings.removeListener(_sync);
      _lifecycle?.dispose();
      _lifecycle = null;
      _foreground = true;
      _paused = false;
    }
    _sync();
  }

  void _setForeground(bool value) {
    _foreground = value;
    _sync();
  }

  /// Turns face gestures on, which opens the camera if something wants it
  /// (and, the first time, the permission prompt). They go back off if
  /// camera access is refused.
  Future<void> enable() async {
    error = null;
    settings.update(() => settings.on = true);
    await _work;
  }

  void disable() => settings.update(() => settings.on = false);

  /// Starts or stops the camera to match [_wanted], one change at a time.
  void _sync() {
    _work = _work.then((_) => _apply());
  }

  Future<void> _apply() async {
    final want = _wanted;
    final config = FaceCameraConfig.of(settings);
    if (running && want) {
      if (!_config!.needsRestart(config)) {
        _source?.frameGap = config.frameGap;
        _config = config;
        return;
      }
      // New camera settings take effect at once: open it again.
      await _stopSource();
    }
    if (!want) {
      if (running) await _stopSource();
      return;
    }
    final source = _source = _makeSource();
    _decider.reset();
    try {
      await source.start(_onFrame, config);
      _config = config;
      running = true;
      error = null;
    } on FaceSourceException catch (e) {
      _source = null;
      error = e.error;
      // No camera to use: the switch goes back off.
      if (e.error != FaceSourceError.failed) {
        settings.update(() => settings.on = false);
      }
    } on Object {
      _source = null;
      error = FaceSourceError.failed;
    }
    notifyListeners();
    // Turned off, paused or sent to the background while it opened.
    if (running && !_wanted) await _apply();
  }

  Future<void> _stopSource() async {
    running = false;
    last = null;
    _decider.reset();
    final source = _source;
    _source = null;
    notifyListeners();
    try {
      await source?.stop();
    } on Object {
      // A camera that fails to close is closed as far as we're concerned.
    }
  }

  void _onFrame(FaceMeasurement m) {
    if (!running) return;
    last = m;
    for (final g in _decider.feed(m, _clock.elapsed, settings)) {
      recognized = g;
      recognizedCount++;
      if (_panels > 0) continue;
      if (settings[g].action case final a?) _actions.add(a);
    }
    // Only the Face gestures panel shows each frame (the face, how far into
    // each gesture): with none open, nothing builds again ten times a second.
    if (_panels > 0) notifyListeners();
  }
}
