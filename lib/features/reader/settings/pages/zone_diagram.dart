import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../reader_models.dart';

/// A zone of the page in the [ZoneDiagram].
enum PageZone { left, centre, right, topLeft, topRight }

/// A page split into its tap zones (left edge, centre, right edge, plus the
/// top corners when [ReaderPrefs.corners] is on), each labelled with its
/// action. Tap a zone to select it ([onSelect]); drag a divider to widen a
/// zone ([onChanged] after each move).
class ZoneDiagram extends StatelessWidget {
  const ZoneDiagram({
    required this.prefs,
    required this.selected,
    required this.onSelect,
    required this.onChanged,
    super.key,
  });

  final ReaderPrefs prefs;
  final PageZone selected;
  final ValueChanged<PageZone> onSelect;
  final VoidCallback onChanged;

  static const height = 190.0;
  static const _corner = 0.16;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final p = prefs;
        final l10n = context.l10n;
        Widget zone(PageZone z, double from, double to, String action) =>
            Positioned(
              left: from * w,
              width: (to - from) * w,
              top: 0,
              bottom: 0,
              child: _Zone(
                name: switch (z) {
                  PageZone.left => l10n.settingsZoneLeft,
                  PageZone.right => l10n.settingsZoneRight,
                  _ => l10n.settingsZoneCentre,
                },
                action: action,
                selected: selected == z,
                onTap: () => onSelect(z),
              ),
            );
        Widget corner(PageZone z, bool leftSide, CornerAction a) => Positioned(
          left: leftSide ? 0 : null,
          right: leftSide ? null : 0,
          top: 0,
          width: w * _corner,
          height: height * 0.24,
          child: _Zone(
            // Corners show only their action.
            name: '',
            action: a.label(l10n),
            selected: selected == z,
            corner: true,
            onTap: () => onSelect(z),
          ),
        );
        Widget divider(double at, ValueChanged<double> move) => Positioned(
          left: at * w - 12,
          width: 24,
          top: 0,
          bottom: 0,
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (d) {
                move(d.delta.dx / w);
                onChanged();
              },
              child: Center(
                child: Container(
                  width: 4,
                  height: 44,
                  decoration: BoxDecoration(
                    color: EncoreColors.amber,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
        );
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: EncoreColors.paperWhite,
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              zone(PageZone.left, 0, p.leftEdge, p.left.label(l10n)),
              zone(
                PageZone.centre,
                p.leftEdge,
                p.rightEdge,
                p.centre.label(l10n),
              ),
              zone(PageZone.right, p.rightEdge, 1, p.right.label(l10n)),
              if (p.corners) ...[
                corner(PageZone.topLeft, true, p.topLeft),
                corner(PageZone.topRight, false, p.topRight),
              ],
              divider(
                p.leftEdge,
                (d) => p.leftEdge = (p.leftEdge + d).clamp(0.1, 0.45),
              ),
              divider(
                p.rightEdge,
                (d) => p.rightEdge = (p.rightEdge + d).clamp(0.55, 0.9),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Zone extends StatelessWidget {
  const _Zone({
    required this.name,
    required this.action,
    required this.selected,
    required this.onTap,
    this.corner = false,
  });

  final String name;
  final String action;
  final bool selected;
  final VoidCallback onTap;
  final bool corner;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF262626);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: selected
              ? EncoreColors.amber.withValues(alpha: 0.35)
              : corner
              ? const Color(0x1A38BDF8)
              : Colors.transparent,
          border: Border.all(
            color: selected ? EncoreColors.amber : const Color(0x22000000),
            width: selected ? 2 : 1,
          ),
        ),
        padding: const EdgeInsets.all(4),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!corner)
                Text(
                  name.toUpperCase(),
                  style: EncoreText.label(
                    size: 9.5,
                    color: ink.withValues(alpha: 0.5),
                  ),
                ),
              Text(
                action,
                textAlign: TextAlign.center,
                maxLines: corner ? 2 : 3,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: corner ? 10 : 12,
                  weight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
