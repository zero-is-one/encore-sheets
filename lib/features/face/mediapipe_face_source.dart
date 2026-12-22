import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';

import 'face_frames.dart';
import 'face_gestures.dart';
import 'face_settings.dart';
import 'face_source.dart';

/// The camera through Google's MediaPipe Face Landmarker (Android and iOS):
/// head angles from the face's transformation matrix and expressions from
/// its blendshape scores. Frames come at most every [FaceCameraConfig.
/// frameGap] ms; MediaPipe drops frames that arrive while one is running.
class MediaPipeFaceSource implements FaceSource {
  CameraController? _camera;
  CameraDescription? _lens;
  FaceLandmarker? _task;
  StreamSubscription<FaceLandmarkerResult>? _results;
  final _clock = Stopwatch()..start();
  int _lastStamp = -1;
  int _lastFrame = -1 << 30;
  int _gap = 80;
  int _turns = 0;

  @override
  set frameGap(int ms) => _gap = ms;

  @override
  Future<void> start(
    void Function(FaceMeasurement m) onFrame,
    FaceCameraConfig config,
  ) async {
    await stop();
    _gap = config.frameGap;
    final lens = _lens = await _pickLens(config.externalCamera);
    try {
      _task = await _createTask(config.processing);
    } on MediaPipeException catch (e) {
      throw FaceSourceException(FaceSourceError.failed, '$e');
    }
    _results = _task!.results.listen(
      (r) => onFrame(_measure(r)),
      onError: (Object _) => onFrame(FaceMeasurement.none),
    );
    final camera = _camera = CameraController(
      lens,
      switch (config.quality) {
        FaceCameraQuality.low => ResolutionPreset.low,
        FaceCameraQuality.medium => ResolutionPreset.medium,
        FaceCameraQuality.high => ResolutionPreset.high,
        FaceCameraQuality.highest => ResolutionPreset.veryHigh,
      },
      enableAudio: false,
      imageFormatGroup: Platform.isIOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.nv21,
    );
    try {
      await camera.initialize();
      await camera.startImageStream(_onImage);
    } on CameraException catch (e) {
      await stop();
      throw _wrap(e);
    }
  }

  /// The front camera, or an external one when asked for and plugged in.
  static Future<CameraDescription> _pickLens(bool external) async {
    final List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } on CameraException catch (e) {
      throw _wrap(e);
    }
    CameraDescription? find(CameraLensDirection d) =>
        cameras.where((c) => c.lensDirection == d).firstOrNull;
    final lens =
        (external ? find(CameraLensDirection.external) : null) ??
        find(CameraLensDirection.front);
    if (lens == null) throw const FaceSourceException(FaceSourceError.noCamera);
    return lens;
  }

  /// The landmarker on the graphics chip when asked for (or, on Automatic,
  /// when this device offers it), falling back to the processor if the
  /// chip refuses.
  static Future<FaceLandmarker> _createTask(FaceProcessing processing) async {
    Future<FaceLandmarker> create(Delegate d) => FaceLandmarker.create(
      FaceLandmarkerOptions(
        model: VisionModels.faceLandmarker,
        runningMode: RunningMode.liveStream,
        delegate: d,
        outputFaceBlendshapes: true,
        outputFacialTransformationMatrixes: true,
      ),
    );
    final gpu = switch (processing) {
      FaceProcessing.cpu => false,
      FaceProcessing.gpu => true,
      FaceProcessing.automatic =>
        (await queryFaceLandmarkerCapabilities()).supportedDelegates.contains(
          Delegate.gpu,
        ),
    };
    if (!gpu) return create(Delegate.cpu);
    try {
      return await create(Delegate.gpu);
    } on TaskException catch (e) {
      if (!e.gpuUnavailable) rethrow;
      return create(Delegate.cpu);
    } on RuntimeUnavailableException {
      return create(Delegate.cpu);
    }
  }

  void _onImage(CameraImage image) {
    final task = _task;
    if (task == null) return;
    final now = _clock.elapsedMilliseconds;
    if (now - _lastFrame < _gap) return;
    _lastFrame = now;
    _lastStamp = now > _lastStamp ? now : _lastStamp + 1;
    _turns = _quarterTurns();
    // On iOS the camera package turns the frames upright itself.
    final turns = Platform.isIOS ? 0 : _turns;
    try {
      task.detectAsync(
        VisionImage.deferred(() => _upright(image, turns)),
        timestampMilliseconds: _lastStamp,
      );
    } on Object {
      // A closed or failed task: the next start makes a new one.
    }
  }

  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// Quarter turns clockwise that stand the sensor's image upright. They
  /// change as the device is rotated, on iOS too.
  int _quarterTurns() {
    final sensor = _lens?.sensorOrientation ?? 0;
    final device = _orientations[_camera?.value.deviceOrientation] ?? 0;
    return ((sensor + device) % 360) ~/ 90;
  }

  static VisionImage _upright(CameraImage image, int turns) {
    final plane = image.planes.first;
    final frame = image.format.group == ImageFormatGroup.bgra8888
        ? bgraToRgb(
            plane.bytes,
            width: image.width,
            height: image.height,
            stride: plane.bytesPerRow,
            turns: turns,
            maxSide: faceFrameMaxSide,
          )
        : nv21ToRgb(
            plane.bytes,
            width: image.width,
            height: image.height,
            stride: plane.bytesPerRow,
            turns: turns,
            maxSide: faceFrameMaxSide,
          );
    return VisionImage.fromPixels(
      pixels: frame.rgb,
      width: frame.width,
      height: frame.height,
      format: VisionPixelFormat.rgb,
    );
  }

  FaceMeasurement _measure(FaceLandmarkerResult r) {
    if (r.faceBlendshapes.isEmpty) return FaceMeasurement(turns: _turns);
    final shapes = {
      for (final c in r.faceBlendshapes.first) c.categoryName ?? '': c.score,
    };
    double s(String name) => shapes[name] ?? 0;
    final head = r.facialTransformationMatrixes.isEmpty
        ? null
        : headAngles(r.facialTransformationMatrixes.first.data);
    // MediaPipe names sides from the person's point of view for an image
    // that isn't mirrored. Android's camera frames aren't; on iOS the
    // camera package mirrors the front camera's.
    final seen = FaceMeasurement(
      yaw: head?.yaw,
      pitch: head?.pitch,
      smile: (s('mouthSmileLeft') + s('mouthSmileRight')) / 2,
      blinkLeft: s('eyeBlinkLeft'),
      blinkRight: s('eyeBlinkRight'),
      browsUp: [
        s('browInnerUp'),
        (s('browOuterUpLeft') + s('browOuterUpRight')) / 2,
      ].reduce((a, b) => a > b ? a : b),
      jawOpen: s('jawOpen'),
      mouthLeft: s('mouthLeft'),
      mouthRight: s('mouthRight'),
      turns: _turns,
    );
    final mirrored =
        Platform.isIOS && _lens?.lensDirection == CameraLensDirection.front;
    return mirrored ? seen.unmirrored : seen;
  }

  static FaceSourceException _wrap(CameraException e) {
    final denied =
        e.code.contains('AccessDenied') ||
        e.code.contains('Permission') ||
        e.code.contains('AccessRestricted');
    return FaceSourceException(
      denied ? FaceSourceError.denied : FaceSourceError.failed,
      e.description ?? e.code,
    );
  }

  @override
  Widget? preview() {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return null;
    return CameraPreview(camera);
  }

  @override
  Future<void> stop() async {
    final camera = _camera;
    final task = _task;
    _camera = null;
    _task = null;
    if (camera != null) {
      try {
        if (camera.value.isStreamingImages) await camera.stopImageStream();
      } on Object {
        // Already stopped.
      }
      await camera.dispose();
    }
    try {
      await task?.dispose();
    } on Object {
      // A failed task has nothing left to close.
    }
    await _results?.cancel();
    _results = null;
  }
}
