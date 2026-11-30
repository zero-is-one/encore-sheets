import 'package:encore_sheets/features/face/face_gestures.dart';
import 'package:encore_sheets/features/face/face_source.dart';

/// A camera that sends whatever [send] is given, or refuses to start with
/// [failWith].
class FakeFaceSource implements FaceSource {
  FakeFaceSource({this.failWith});

  FaceSourceError? failWith;
  void Function(FaceMeasurement m)? _onFrame;
  int starts = 0;
  int stops = 0;

  bool get started => _onFrame != null;

  @override
  Future<void> start(void Function(FaceMeasurement m) onFrame) async {
    starts++;
    if (failWith case final e?) throw FaceSourceException(e);
    _onFrame = onFrame;
  }

  @override
  Future<void> stop() async {
    if (_onFrame != null) stops++;
    _onFrame = null;
  }

  void send(FaceMeasurement m) => _onFrame?.call(m);
}
