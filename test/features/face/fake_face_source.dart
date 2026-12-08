import 'package:encore_sheets/features/face/face_gestures.dart';
import 'package:encore_sheets/features/face/face_source.dart';
import 'package:material_ui/material_ui.dart';

/// A camera that sends whatever [send] is given, or refuses to start with
/// [failWith].
class FakeFaceSource implements FaceSource {
  FakeFaceSource({this.failWith});

  FaceSourceError? failWith;
  void Function(FaceMeasurement m)? _onFrame;
  int starts = 0;
  int stops = 0;
  FaceCameraConfig? config;
  int? gap;

  bool get started => _onFrame != null;

  @override
  Future<void> start(
    void Function(FaceMeasurement m) onFrame,
    FaceCameraConfig config,
  ) async {
    starts++;
    if (failWith case final e?) throw FaceSourceException(e);
    this.config = config;
    gap = config.frameGap;
    _onFrame = onFrame;
  }

  @override
  set frameGap(int ms) => gap = ms;

  @override
  Widget? preview() => null;

  @override
  Future<void> stop() async {
    if (_onFrame != null) stops++;
    _onFrame = null;
  }

  void send(FaceMeasurement m) => _onFrame?.call(m);
}
