import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../widgets/reader_segmented.dart';

/// The crop box being edited (page fractions) and its straightening angle.
class CropDraft extends ChangeNotifier {
  static const initial = Rect.fromLTRB(0.06, 0.04, 0.94, 0.96);
  Rect rect = initial;
  double angle = 0;

  /// 0 This page, 1 All pages, 2 Auto-fit every page.
  int scope = 0;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// Crop handles over the page: the area outside the box is dimmed, and
/// each corner handle drags its corner.
class CropHandles extends StatelessWidget {
  const CropHandles({required this.draft, super.key});

  final CropDraft draft;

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
              left: at.dx - 16,
              top: at.dy - 16,
              child: GestureDetector(
                onPanUpdate: (d) => draft.update(() {
                  final dx = d.delta.dx / s.width;
                  final dy = d.delta.dy / s.height;
                  var l = r.left, t = r.top, rr = r.right, b = r.bottom;
                  corner.x < 0 ? l += dx : rr += dx;
                  corner.y < 0 ? t += dy : b += dy;
                  draft.rect = Rect.fromLTRB(
                    l.clamp(0, rr - 0.2),
                    t.clamp(0, b - 0.2),
                    rr.clamp(l + 0.2, 1),
                    b.clamp(t + 0.2, 1),
                  );
                }),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: EncoreColors.amber,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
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

/// The bar under the page while cropping: straighten angle, scope
/// (This page / All pages / Auto all), Reset and Done.
class CropBar extends StatelessWidget {
  const CropBar({required this.draft, required this.onDone, super.key});

  final CropDraft draft;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final degrees = NumberFormat('0.0', l10n.localeName);
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => FrostedPanel(
        width: 520,
        radius: 20,
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                AppIcon(
                  TablerIcons.rotate,
                  size: 14,
                  color: EncoreColors.white(0.6),
                ),
                const SizedBox(width: 8),
                Text(l10n.cropStraighten, style: EncoreText.sans(size: 13)),
                Expanded(
                  child: SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: EncoreColors.amber,
                      thumbColor: EncoreColors.amber,
                      inactiveTrackColor: EncoreColors.white(0.15),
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
                      size: 12.5,
                      color: EncoreColors.white(0.6),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ReaderSegmented(
              height: 36,
              options: [
                (null, l10n.cropScopeThisPage),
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
