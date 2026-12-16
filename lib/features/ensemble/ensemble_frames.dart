part of 'ensemble_session.dart';

/// A follower's screen, sent while the remote control watches it.
extension EnsembleFrames on Ensemble {
  void _startFrames() {
    _frames?.cancel();
    _frames = Timer.periodic(
      const Duration(milliseconds: 800),
      (_) => unawaited(_sendFrame()),
    );
  }

  void _stopFrames() {
    _frames?.cancel();
    _frames = null;
  }

  Future<void> _sendFrame() async {
    if (_capturing) return;
    final boundary = Ensemble.screenKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    _capturing = true;
    try {
      final view = ui.PlatformDispatcher.instance.views.firstOrNull;
      final ratio = view == null ? 1.0 : 1 / view.devicePixelRatio;
      final img = await boundary.toImage(pixelRatio: ratio * 0.75);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) return;
      _leader?.send({
        't': EnsembleMsg.frame,
        'png': base64Encode(Uint8List.sublistView(data)),
      });
    } on Object {
      return;
    } finally {
      _capturing = false;
    }
  }
}
