import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../widgets/reader_segmented.dart';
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
      draft.rect = Rect.fromLTRB(
        corner.x < 0 ? x.clamp(0, r.right - min) : r.left,
        corner.y < 0 ? y.clamp(0, r.bottom - min) : r.top,
        corner.x > 0 ? x.clamp(r.left + min, 1) : r.right,
        corner.y > 0 ? y.clamp(r.top + min, 1) : r.bottom,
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

/// The bar under the page while cropping: in Two pages, which page of the
/// spread is being cropped; straighten angle, scope (This page / All
/// pages / Auto all), Reset and Done.
class CropBar extends StatelessWidget {
  const CropBar({
    required this.draft,
    required this.pages,
    required this.onSelectPage,
    required this.onDone,
    super.key,
  });

  final CropDraft draft;

  /// The pages showing (0-based): one, or the two of a spread.
  final List<int> pages;
  final ValueChanged<int> onSelectPage;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final degrees = NumberFormat('0.0', l10n.localeName);
    final spread = pages.length > 1;
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => FrostedPanel(
        width: 520,
        radius: 20,
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (spread) ...[
              ReaderSegmented(
                height: 36,
                options: [for (final p in pages) (null, l10n.cropPage(p + 1))],
                selected: pages.indexOf(draft.page).clamp(0, pages.length - 1),
                onSelect: (i) => onSelectPage(pages[i]),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                AppIcon(
                  TablerIcons.rotate,
                  size: 14,
                  color: EncoreColors.textTertiary,
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.cropStraighten,
                  style: EncoreText.sans(size: TextSize.callout),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: EncoreColors.amber,
                      thumbColor: EncoreColors.amber,
                      inactiveTrackColor: EncoreColors.fillStrong,
                      overlayShape: SliderComponentShape.noOverlay,
                    ),
                    // The page's rotation: physical, minus (anticlockwise)
                    // on the left in every language.
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Slider(
                        value: draft.angle,
                        min: -10,
                        max: 10,
                        onChanged: (v) => draft.update(() => draft.angle = v),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    l10n.cropAngle(degrees.format(draft.angle)),
                    textAlign: TextAlign.end,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ReaderSegmented(
              height: 36,
              options: [
                (
                  null,
                  spread ? l10n.cropScopeThesePages : l10n.cropScopeThisPage,
                ),
                (null, l10n.cropScopeAllPages),
                (null, l10n.cropScopeAutoAll),
              ],
              selected: draft.scope,
              onSelect: (i) => draft.update(() => draft.scope = i),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                SoftButton(
                  label: l10n.commonReset,
                  height: 38,
                  radius: 10,
                  fontSize: 13,
                  onTap: () => draft.update(() {
                    draft.rect = const Rect.fromLTRB(0, 0, 1, 1);
                    draft.angle = 0;
                  }),
                ),
                const Spacer(),
                AmberButton(
                  label: l10n.commonDone,
                  height: 38,
                  radius: 10,
                  fontSize: 13,
                  onTap: onDone,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
