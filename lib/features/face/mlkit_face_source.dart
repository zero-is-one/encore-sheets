import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'face_gestures.dart';
import 'face_source.dart';

/// The front camera at low resolution through ML Kit face detection
/// (Android and iOS only). At most [maxFps] frames are processed a second;
/// frames that arrive while one is being processed are dropped.
class MlKitFaceSource implements FaceSource {
  MlKitFaceSource({this.maxFps = 8});

  final int maxFps;

  CameraController? _camera;
  FaceDetector? _detector;
  bool _busy = false;
  DateTime _lastFrame = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Future<void> start(void Function(FaceMeasurement m) onFrame) async {
    await stop();
    final CameraDescription front;
    try {
      final cameras = await availableCameras();
      front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => throw const FaceSourceException(FaceSourceError.noCamera),
      );
    } on CameraException catch (e) {
      throw _wrap(e);
    }
    final camera = _camera = CameraController(
      front,
      ResolutionPreset.low,
      enableAudio: false,
      imageFormatGroup: Platform.isIOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.nv21,
    );
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        enableContours: true,
        // Euler Y is only reliable in accurate mode; frames are small.
        performanceMode: FaceDetectorMode.accurate,
        minFaceSize: 0.2,
      ),
    );
    try {
      await camera.initialize();
      await camera.startImageStream(
        (image) => unawaited(_process(image, front, onFrame)),
      );
    } on CameraException catch (e) {
      await stop();
      throw _wrap(e);
    }
  }

  Future<void> _process(
    CameraImage image,
    CameraDescription front,
    void Function(FaceMeasurement m) onFrame,
  ) async {
    final now = DateTime.now();
    if (_busy || now.difference(_lastFrame).inMilliseconds < 1000 ~/ maxFps) {
      return;
    }
    final detector = _detector;
    final input = _inputImage(image, front);
    if (detector == null || input == null) return;
    _busy = true;
    _lastFrame = now;
    try {
      final faces = await detector.processImage(input);
      if (_detector != detector) return;
      onFrame(faces.isEmpty ? FaceMeasurement.none : _measure(_largest(faces)));
    } on Object {
      // A frame ML Kit couldn't read: skip it.
    } finally {
      _busy = false;
    }
  }

  static Face _largest(List<Face> faces) => faces.reduce(
    (a, b) =>
        a.boundingBox.width * a.boundingBox.height >=
            b.boundingBox.width * b.boundingBox.height
        ? a
        : b,
  );

  static FaceMeasurement _measure(Face f) {
    final upper = f.contours[FaceContourType.upperLipBottom]?.points;
    final lower = f.contours[FaceContourType.lowerLipTop]?.points;
    return FaceMeasurement(
      yaw: f.headEulerAngleY,
      leftEyeOpen: f.leftEyeOpenProbability,
      rightEyeOpen: f.rightEyeOpenProbability,
      mouthOpen: upper == null || lower == null
          ? null
          : mouthOpenRatio(upper, lower),
    );
  }

  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// The frame as ML Kit wants it, rotated upright (null if its format
  /// isn't one ML Kit reads from bytes).
  InputImage? _inputImage(CameraImage image, CameraDescription front) {
    final sensor = front.sensorOrientation;
    final InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensor);
    } else {
      final device = _orientations[_camera?.value.deviceOrientation] ?? 0;
      rotation = InputImageRotationValue.fromRawValue((sensor + device) % 360);
    }
    final format = InputImageFormatValue.fromRawValue(image.format.raw as int);
    if (rotation == null || format == null || image.planes.length != 1) {
      return null;
    }
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  static FaceSourceException _wrap(CameraException e) {
    final denied =
        e.code.contains('AccessDenied') || e.code.contains('Permission');
    return FaceSourceException(
      denied ? FaceSourceError.denied : FaceSourceError.failed,
      e.description ?? e.code,
    );
  }

  @override
  Future<void> stop() async {
    final camera = _camera;
    final detector = _detector;
    _camera = null;
    _detector = null;
    if (camera != null) {
      try {
        if (camera.value.isStreamingImages) await camera.stopImageStream();
      } on Object {
        // Already stopped.
      }
      await camera.dispose();
    }
    await detector?.close();
  }
}
