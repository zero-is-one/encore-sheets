import 'package:flutter/gestures.dart';

/// A per-finger drag that claims its finger on the first movement of any
/// size, instead of waiting for the touch slop as
/// [ImmediateMultiDragGestureRecognizer] does. A competing gesture (the
/// page's zoom) never gets the chance to take the finger, and no movement
/// is held back as slop.
///
/// The [Drag]'s first update carries the finger's start in
/// `globalPosition` and the movement so far in `delta`; later updates carry
/// the finger's current position.
class GrabDragGestureRecognizer extends MultiDragGestureRecognizer {
  GrabDragGestureRecognizer({super.debugOwner});

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _GrabPointerState(event.position, event.kind, gestureSettings);

  @override
  String get debugDescription => 'grab drag';
}

class _GrabPointerState extends MultiDragPointerState {
  _GrabPointerState(super.initialPosition, super.kind, super.gestureSettings);

  @override
  void checkForResolutionAfterMove() {
    if (pendingDelta != Offset.zero) resolve(GestureDisposition.accepted);
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) {
    starter(initialPosition);
  }
}
