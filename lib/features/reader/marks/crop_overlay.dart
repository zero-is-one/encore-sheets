import 'dart:math' as math;

import 'package:flutter/gestures.dart' show Drag;
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import 'crop_draft.dart';
import 'grab_drag_recognizer.dart';

export 'crop_draft.dart';

/// The other page of the spread while cropping: dimmed a little, showing
/// its crop as it will look; a tap makes it the page being cropped.
class CropOtherPage extends StatelessWidget {
  const CropOtherPage({required this.onSelect, super.key});

  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      child: const ColoredBox(color: EncoreColors.scrimFaint),
    );
  }
}

/// Crop handles over the page: the area outside the box is dimmed, and
/// each corner handle drags its corner. A handle takes the finger as soon
/// as it touches (before the page's zoom can), and its corner stays under
/// the finger, at the spot it was grabbed, for the whole drag. Two fingers
/// can drag two corners at once.
class CropHandles extends StatelessWidget {
  const CropHandles({required this.draft, super.key});

  final CropDraft draft;

  /// The dot, and the larger square around it that takes a touch.
  static const dot = 32.0;
  static const touch = 48.0;

  /// The smallest the box gets, as a fraction of the page.
  static const minSide = 0.2;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final s = box.biggest;
          final r = draft.rect;
          final px = Rect.fromLTRB(
            r.left * s.width,
            r.top * s.height,
            r.right * s.width,
            r.bottom * s.height,
          );
          Widget handle(Alignment corner) {
            final at = corner.withinRect(px);
            return Positioned(
              left: at.dx - touch / 2,
              top: at.dy - touch / 2,
              width: touch,
              height: touch,
              child: RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                gestures: {
                  GrabDragGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        GrabDragGestureRecognizer
                      >(
                        GrabDragGestureRecognizer.new,
                        (g) =>
                            g.onStart = (finger) =>
                                _CornerDrag(context, draft, corner, finger),
                      ),
                },
                child: Center(
                  child: Container(
                    width: dot,
                    height: dot,
                    decoration: BoxDecoration(
                      color: EncoreColors.amber,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
              ),
            );
          }

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: _Dim(px))),
              ),
              Positioned.fromRect(
                rect: px,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: draft.angle * 3.14159 / 180,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: EncoreColors.amber, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
              for (final c in [
                Alignment.topLeft,
                Alignment.topRight,
                Alignment.bottomLeft,
                Alignment.bottomRight,
              ])
                handle(c),
            ],
          );
        },
      ),
    );
  }
}

/// One finger dragging one corner of the crop box. The corner goes where
/// the finger is (less where on the dot it was grabbed), worked out from
/// the finger's position each time, so no movement is lost.
class _CornerDrag implements Drag {
  _CornerDrag(this.overlay, this.draft, this.corner, Offset finger) {
    final at = corner.withinRect(_px(draft.rect));
    _grab = at - _local(finger);
  }

  /// The handles' layout, whose box is the page.
  final BuildContext overlay;
  final CropDraft draft;
  final Alignment corner;
  late final Offset _grab;

  /// The first update gives where the finger started plus how far it has
  /// moved since; later ones give where it is.
  bool _started = false;

  RenderBox? get _box => overlay.findRenderObject() as RenderBox?;

  Offset _local(Offset global) => _box?.globalToLocal(global) ?? global;

  Rect _px(Rect r) {
    final s = _box?.size ?? Size.zero;
    return Rect.fromLTRB(
      r.left * s.width,
      r.top * s.height,
      r.right * s.width,
      r.bottom * s.height,
    );
  }

  @override
  void update(DragUpdateDetails d) {
    final s = _box?.size;
    if (s == null || s.isEmpty) return;
    final finger = _started ? d.globalPosition : d.globalPosition + d.delta;
    _started = true;
    final p = _local(finger) + _grab;
    final x = p.dx / s.width, y = p.dy / s.height;
    const min = CropHandles.minSide;
    draft.update(() {
      final r = draft.rect;
      // A box fitted to the print can be smaller than [min] at the page's
      // edge: the page ends first there.
      draft.rect = Rect.fromLTRB(
        corner.x < 0 ? x.clamp(0, math.max(0, r.right - min)) : r.left,
        corner.y < 0 ? y.clamp(0, math.max(0, r.bottom - min)) : r.top,
        corner.x > 0 ? x.clamp(math.min(1, r.left + min), 1) : r.right,
        corner.y > 0 ? y.clamp(math.min(1, r.top + min), 1) : r.bottom,
      );
    });
  }

  @override
  void end(DragEndDetails details) {}

  @override
  void cancel() {}
}

class _Dim extends CustomPainter {
  const _Dim(this.keep);

  final Rect keep;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(keep);
    canvas.drawPath(path, Paint()..color = const Color(0x8C000000));
  }

  @override
  bool shouldRepaint(_Dim old) => old.keep != keep;
}
