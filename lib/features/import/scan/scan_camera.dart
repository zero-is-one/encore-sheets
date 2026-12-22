import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../face/face_frames.dart';
import 'page_hold.dart';
import 'scan_processing.dart';

/// Where the scan camera is.
enum ScanCameraStatus { starting, live, denied, failed }

/// Auto-capture stays as last set while the app runs.
bool _autoCapture = false;

/// The back camera for scanning (Android and iOS): a live view, the page
/// outline found in it a few times a second, and photos taken without
/// leaving the app. With [autoCapture] on, [onHeld] is called once a page
/// has held still (see [PageHold]).
class ScanCamera extends ChangeNotifier {
  ScanCamera({this.onHeld});

  /// Called when auto-capture should take the photo.
  VoidCallback? onHeld;

  CameraController? _camera;
  CameraDescription? _lens;
  final hold = PageHold();
  final _clock = Stopwatch()..start();
  int _lastFrame = -1 << 30;
  bool _finding = false;
  bool _disposed = false;

  /// Gap between frames checked for the page, in ms.
  static const frameGap = 200;

  /// Longest side of the frames checked for the page.
  static const frameSide = 200;

  ScanCameraStatus status = ScanCameraStatus.starting;

  /// The page's corners in the live view (fractions, clockwise from
  /// top-left), or null while none is found.
  List<Offset>? corners;

  bool get autoCapture => _autoCapture;
  set autoCapture(bool on) {
    _autoCapture = on;
    hold.restart();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The live view, with [overlay] laid over it at the same size; null
  /// until the camera runs.
  Widget? preview({Widget? overlay}) {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return null;
    return CameraPreview(camera, child: overlay);
  }

  /// Opens the camera (again, after [stop]).
  Future<void> start() async {
    if (_camera != null) return;
    status = ScanCameraStatus.starting;
    _notify();
    CameraController? camera;
    try {
      final lens = _lens ??= await _pickLens();
      if (lens == null) {
        status = ScanCameraStatus.failed;
        return _notify();
      }
      // Started again meanwhile: that start goes on.
      if (_camera != null) return;
      camera = _camera = CameraController(
        lens,
        ResolutionPreset.max,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );
      await camera.initialize();
      // Stopped while opening.
      if (_disposed || _camera != camera) return await camera.dispose();
      // A flash glares on paper.
      await camera.setFlashMode(FlashMode.off).catchError((_) {});
      await camera.startImageStream(_onImage);
      status = ScanCameraStatus.live;
    } on Object catch (e) {
      if (camera != null && _camera != camera) {
        // Stopped while opening: nothing went wrong that matters.
        return;
      }
      await stop();
      status = e is CameraException && _denied(e)
          ? ScanCameraStatus.denied
          : ScanCameraStatus.failed;
    }
    _notify();
  }

  /// The back camera, or any other there is.
  static Future<CameraDescription?> _pickLens() async {
    final cameras = await availableCameras();
    CameraDescription? find(CameraLensDirection d) =>
        cameras.where((c) => c.lensDirection == d).firstOrNull;
    return find(CameraLensDirection.back) ??
        find(CameraLensDirection.external) ??
        cameras.firstOrNull;
  }

  static bool _denied(CameraException e) =>
      e.code.contains('AccessDenied') ||
      e.code.contains('Permission') ||
      e.code.contains('AccessRestricted');

  void _onImage(CameraImage image) {
    final now = _clock.elapsedMilliseconds;
    if (_finding || now - _lastFrame < frameGap) return;
    _lastFrame = now;
    _finding = true;
    try {
      final frame = _upright(image, _quarterTurns());
      corners = pageCornersInRgb(frame.rgb, frame.width, frame.height);
      final held = hold.update(corners, _clock.elapsed);
      _notify();
      if (held && _autoCapture) onHeld?.call();
    } on Object {
      // A frame in a format we can't read: skip it.
    } finally {
      _finding = false;
    }
  }

  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// Quarter turns clockwise that stand the camera's image upright, as
  /// the live view shows it.
  int _quarterTurns() {
    // On iOS the camera package turns the frames upright itself.
    if (Platform.isIOS) return 0;
    final lens = _lens;
    final sensor = lens?.sensorOrientation ?? 0;
    final device = _orientations[_camera?.value.deviceOrientation] ?? 0;
    final degrees = lens?.lensDirection == CameraLensDirection.front
        ? sensor + device
        : sensor - device + 360;
    return (degrees % 360) ~/ 90;
  }

  static RgbFrame _upright(CameraImage image, int turns) {
    final plane = image.planes.first;
    return image.format.group == ImageFormatGroup.bgra8888
        ? bgraToRgb(
            plane.bytes,
            width: image.width,
            height: image.height,
            stride: plane.bytesPerRow,
            turns: turns,
            maxSide: frameSide,
          )
        : nv21ToRgb(
            plane.bytes,
            width: image.width,
            height: image.height,
            stride: plane.bytesPerRow,
            turns: turns,
            maxSide: frameSide,
          );
  }

  /// Takes a photo (a JPEG file), or null when the camera isn't ready or
  /// is already taking one.
  Future<XFile?> takePicture() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return null;
    if (camera.value.isTakingPicture) return null;
    hold.taken(corners);
    try {
      return await camera.takePicture();
    } on CameraException {
      // Some cameras can't take a photo while frames stream: pause them.
      if (!camera.value.isStreamingImages) rethrow;
      await camera.stopImageStream();
      try {
        return await camera.takePicture();
      } finally {
        if (_camera == camera) await camera.startImageStream(_onImage);
      }
    }
  }

  /// Closes the camera (the app went to the background, or the scan
  /// moved on to review).
  Future<void> stop() async {
    final camera = _camera;
    _camera = null;
    corners = null;
    hold.reset();
    if (camera == null) return;
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
    } on Object {
      // Already stopped.
    }
    await camera.dispose();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop());
    super.dispose();
  }
}
