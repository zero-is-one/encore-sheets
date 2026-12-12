import 'package:material_ui/material_ui.dart';

import 'face_gestures.dart';
import 'face_settings.dart';

/// Why the camera couldn't start.
enum FaceSourceError {
  /// The person said no to camera access (or it's off in system settings).
  denied,

  /// There's no camera to use.
  noCamera,

  /// Anything else the camera or face detection threw.
  failed,
}

/// Thrown by [FaceSource.start].
class FaceSourceException implements Exception {
  const FaceSourceException(this.error, [this.detail]);

  final FaceSourceError error;
  final String? detail;

  @override
  String toString() => 'FaceSourceException($error, $detail)';
}

/// The camera settings a [FaceSource] starts with. A change to any of them
/// restarts the camera.
@immutable
class FaceCameraConfig {
  const FaceCameraConfig({
    this.quality = FaceCameraQuality.low,
    this.frameGap = 80,
    this.processing = FaceProcessing.automatic,
    this.externalCamera = false,
  });

  FaceCameraConfig.of(FaceSettings s)
    : quality = s.quality,
      frameGap = s.frameGap,
      processing = s.processing,
      externalCamera = s.externalCamera;

  final FaceCameraQuality quality;

  /// Least time between checked frames, in ms.
  final int frameGap;
  final FaceProcessing processing;
  final bool externalCamera;

  /// Settings that need the camera or detector opened again.
  bool needsRestart(FaceCameraConfig other) =>
      quality != other.quality ||
      processing != other.processing ||
      externalCamera != other.externalCamera;

  @override
  bool operator ==(Object other) =>
      other is FaceCameraConfig &&
      !needsRestart(other) &&
      frameGap == other.frameGap;

  @override
  int get hashCode =>
      Object.hash(quality, frameGap, processing, externalCamera);
}

/// A camera seen as face measurements. The real one is
/// `MediaPipeFaceSource`; tests use a fake.
abstract class FaceSource {
  /// Opens the camera (the first time, the OS asks for permission) and
  /// sends a [FaceMeasurement] per checked frame to [onFrame]. Throws a
  /// [FaceSourceException] if it can't.
  Future<void> start(
    void Function(FaceMeasurement m) onFrame,
    FaceCameraConfig config,
  );

  /// Takes a new [FaceCameraConfig.frameGap] without restarting.
  set frameGap(int ms);

  /// The live camera image, mirrored like a mirror; null when there's
  /// none to show.
  Widget? preview();

  /// Closes the camera. Safe to call when not started.
  Future<void> stop();
}
