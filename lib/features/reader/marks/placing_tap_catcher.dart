import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import 'fingers_on_pages.dart';

/// Over one page while the Buttons editor places a jump:
/// where a finger lifts is the spot, reported to [onPlace] in page
/// fractions. While the finger is down a loupe shows the spot magnified
/// above it, so a small sign under the fingertip can still be hit; sliding
/// the finger moves the spot. A second finger (panning or zooming the
/// page) places nothing. A mouse or pen places on a click, so a mouse drag
/// still pans the page.
class PlacingTapCatcher extends StatefulWidget {
  const PlacingTapCatcher({required this.onPlace, super.key});

  final ValueChanged<Offset> onPlace;

  @override
  State<PlacingTapCatcher> createState() => _PlacingTapCatcherState();
}

class _PlacingTapCatcherState extends State<PlacingTapCatcher> {
  /// The loupe's diameter, and how far above the finger it floats.
  static const _size = 110.0;
  static const _lift = 90.0;

  int? _finger;
  bool _cancelled = false;
  Offset? _start;
  OverlayEntry? _loupe;
  Offset _at = Offset.zero;

  @override
  void dispose() {
    _hideLoupe();
    super.dispose();
  }

  void _pointerDown(PointerDownEvent e) {
    if (!fingersOnPages.land(e.pointer, _cancel)) return;
    _finger = e.pointer;
    _cancelled = false;
    _start = e.position;
    if (e.kind == PointerDeviceKind.touch) _showLoupe(e.position);
  }

  void _cancel() {
    _cancelled = true;
    _hideLoupe();
  }

  void _pointerMove(PointerMoveEvent e) {
    if (e.pointer != _finger || _cancelled) return;
    if (e.kind != PointerDeviceKind.touch) {
      // A mouse or pen that moves is dragging the page, not placing.
      if ((e.position - _start!).distance > kTouchSlop) _cancelled = true;
      return;
    }
    _at = e.position;
    _loupe?.markNeedsBuild();
  }

  void _pointerUp(PointerUpEvent e) {
    fingersOnPages.lift(e.pointer);
    if (e.pointer != _finger) return;
    _finger = null;
    _hideLoupe();
    // The page may have gone under the finger.
    if (_cancelled || !mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final local = box.globalToLocal(e.position);
    widget.onPlace(
      Offset(
        (local.dx / box.size.width).clamp(0.02, 0.98),
        (local.dy / box.size.height).clamp(0.02, 0.98),
      ),
    );
  }

  void _pointerCancel(PointerCancelEvent e) {
    fingersOnPages.lift(e.pointer);
    if (e.pointer != _finger) return;
    _finger = null;
    _hideLoupe();
  }

  /// The loupe lives in the screen's overlay, outside the page's zoom, so
  /// it magnifies what's on screen at any zoom.
  void _showLoupe(Offset at) {
    _at = at;
    _loupe = OverlayEntry(builder: _buildLoupe);
    Overlay.maybeOf(context)?.insert(_loupe!);
  }

  void _hideLoupe() {
    _loupe?.remove();
    _loupe?.dispose();
    _loupe = null;
  }

  Widget _buildLoupe(BuildContext context) {
    final overlay = Overlay.of(context).context.findRenderObject();
    final at = overlay is RenderBox ? overlay.globalToLocal(_at) : _at;
    // Below the finger near the top of the screen, else above it.
    final lift = at.dy < _lift + _size ? -_lift : _lift;
    return Positioned(
      left: at.dx - _size / 2,
      top: at.dy - lift - _size / 2,
      child: IgnorePointer(
        child: Stack(
          alignment: Alignment.center,
          children: [
            RawMagnifier(
              size: const Size.square(_size),
              magnificationScale: 2,
              focalPointOffset: Offset(0, lift),
              decoration: const MagnifierDecoration(
                shape: CircleBorder(
                  side: BorderSide(color: EncoreColors.amber, width: 3),
                ),
              ),
            ),
            // The spot itself, at the loupe's center.
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: EncoreColors.amber, width: 2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _pointerDown,
    onPointerMove: _pointerMove,
    onPointerUp: _pointerUp,
    onPointerCancel: _pointerCancel,
    child: const SizedBox.expand(),
  );
}
