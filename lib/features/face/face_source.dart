import 'face_gestures.dart';

/// Why the camera couldn't start.
enum FaceSourceError {
  /// The person said no to camera access (or it's off in system settings).
  denied,

  /// There's no front camera.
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

/// The front camera seen as face measurements. The real one is
/// `MlKitFaceSource`; tests use a fake.
abstract class FaceSource {
  /// Opens the camera (the first time, the OS asks for permission) and
  /// sends a [FaceMeasurement] per processed frame to [onFrame]. Throws a
  /// [FaceSourceException] if it can't.
  Future<void> start(void Function(FaceMeasurement m) onFrame);

  /// Closes the camera. Safe to call when not started.
  Future<void> stop();
}
