import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Drags the note being typed. Laid over the editor without hiding it:
/// taps, holds and double taps still reach the letters. A finger drags the
/// note from anywhere on it; a mouse or pen by its edge, or any part clear
/// of the letters ([field], in this widget's pixels), where dragging
/// selects text.
class TextDragArea extends StatelessWidget {
  const TextDragArea({
    required this.field,
    required this.onStart,
    required this.onMove,
    required this.onEnd,
    super.key,
  });

  final Rect field;
  final VoidCallback onStart;

  /// The drag went this much further, in the page's pixels.
  final ValueChanged<Offset> onMove;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.translucent,
    excludeFromSemantics: true,
    gestures: {
      _NoteDrag: GestureRecognizerFactoryWithHandlers<_NoteDrag>(
        _NoteDrag.new,
        (drag) => drag
          ..field = field
          ..dragStartBehavior = DragStartBehavior.down
          // Sooner than the text field, which would move its caret.
          ..gestureSettings = const DeviceGestureSettings(touchSlop: 4)
          ..onStart = ((_) => onStart())
          ..onUpdate = ((d) => onMove(d.delta))
          ..onEnd = ((_) => onEnd()),
      ),
    },
  );
}

class _NoteDrag extends PanGestureRecognizer {
  Rect field = Rect.zero;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      (event.kind == PointerDeviceKind.touch ||
          !field.contains(event.localPosition)) &&
      super.isPointerAllowed(event);
}
