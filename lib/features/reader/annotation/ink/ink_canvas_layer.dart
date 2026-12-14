part of 'ink_canvas.dart';

/// When the toast that the layer is hidden last showed, on any page.
Duration? _hiddenToastAt;

/// The toast shows at most this often, however many presses try.
const _hiddenToastGap = Duration(seconds: 3);

/// Marking up on a hidden layer: new ink would land where it isn't shown,
/// so nothing is drawn, erased, placed or selected, and a toast says why.
extension _Layer on _InkCanvasState {
  /// Whether the layer new ink goes on is shown. When it isn't, says so
  /// (not again within [_hiddenToastGap]).
  bool _layerShown(Duration now) {
    if (layerVisible(AnnotationSession.activeLayerId)) return true;
    final last = _hiddenToastAt;
    if (last == null || now < last || now - last >= _hiddenToastGap) {
      _hiddenToastAt = now;
      showAppToast(context, context.l10n.inkLayerHidden);
    }
    return false;
  }
}
