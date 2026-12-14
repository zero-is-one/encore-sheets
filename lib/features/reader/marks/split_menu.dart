import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../display_modes.dart';
import 'score_marks.dart';

/// Lines of music on a page, top to bottom, as fractions of its height.
typedef PageLineSpans = List<({double top, double bottom})>;

/// The split line's lowest and highest place (fractions of the page).
const splitMin = 0.2;
const splitMax = 0.8;

/// The middle of the gap between two lines of music nearest [at], kept
/// where a split can go; null when no gap is there. [lines] are top to
/// bottom.
double? nearestGap(double at, PageLineSpans lines) {
  double? best;
  for (var i = 1; i < lines.length; i++) {
    final gap = (lines[i - 1].bottom + lines[i].top) / 2;
    if (gap < splitMin || gap > splitMax) continue;
    if (best == null || (gap - at).abs() < (best - at).abs()) best = gap;
  }
  return best;
}

/// What the split menu changes on a score's marks.
extension SplitEdits on ScoreMarks {
  void resetSplit(int page) {
    splits.remove(page);
    changed();
  }

  /// Every one of [count] pages splits where [page] does.
  void useSplitEverywhere(int page, int count) {
    final at = splitOf(page);
    for (var p = 0; p < count; p++) {
      at == ScoreMarks.defaultSplit ? splits.remove(p) : splits[p] = at;
    }
    changed();
  }

  /// Every split back in the middle, and every page stopping at it.
  void resetSplits() {
    splits.clear();
    noStops.clear();
    changed();
  }

  void toggleStop(int page) {
    if (!noStops.remove(page)) noStops.add(page);
    changed();
  }

  void moveSplit(int page, double at) {
    splits[page] = at;
    changed();
  }
}

enum _SplitChoice { snap, reset, everywhere, resetAll, stop, turnOff }

/// Opens the menu for [page]'s split line at [at] (global) and does what's
/// picked. [lines] gives the page's lines of music for snapping (null
/// while unknown); [pageCount] is the score's length; [onTurnOff] turns
/// Stop at splits off for the score.
Future<void> showSplitMenu(
  BuildContext context, {
  required Offset at,
  required ScoreMarks marks,
  required int page,
  required int pageCount,
  required VoidCallback? onTurnOff,
  PageLineSpans? Function()? lines,
}) async {
  final l10n = context.l10n;
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  final local = overlay.globalToLocal(at);
  final percent = (marks.splitOf(page) * 100).round();
  final gap = switch (lines?.call()) {
    final l? => nearestGap(marks.splitOf(page), l),
    null => null,
  };
  final stops = marks.stopsAt(page);
  final picked = await showMenu<_SplitChoice>(
    context: context,
    position: RelativeRect.fromRect(
      Rect.fromCenter(center: local, width: 1, height: 1),
      Offset.zero & overlay.size,
    ),
    color: EncoreColors.ink,
    constraints: const BoxConstraints(minWidth: 260, maxWidth: 320),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: EncoreColors.border),
    ),
    items: [
      _note(
        TablerIcons.separator_horizontal,
        l10n.splitMenuTitle(page + 1),
        trailing: l10n.splitMenuPercent(percent),
        strong: true,
      ),
      _item(
        _SplitChoice.snap,
        TablerIcons.magnet,
        l10n.splitSnapToGap,
        enabled: gap != null,
      ),
      _item(
        _SplitChoice.reset,
        TablerIcons.arrows_vertical,
        l10n.splitResetMiddle,
      ),
      const PopupMenuDivider(),
      _item(
        _SplitChoice.everywhere,
        TablerIcons.copy,
        l10n.splitUseEverywhere,
        hint: l10n.splitUseEverywhereHint(percent),
      ),
      _item(
        _SplitChoice.resetAll,
        TablerIcons.refresh,
        l10n.splitResetEverywhere,
      ),
      const PopupMenuDivider(),
      _item(
        _SplitChoice.stop,
        TablerIcons.player_skip_forward,
        stops ? l10n.splitNoStop : l10n.splitStopHere,
        hint: stops ? l10n.splitNoStopHint : l10n.splitStopHereHint,
      ),
      if (onTurnOff != null)
        _item(
          _SplitChoice.turnOff,
          TablerIcons.square,
          l10n.splitTurnOff,
          hint: switch (DisplayModes.inUse) {
            final m? => l10n.splitTurnOffInMode(m.title(l10n)),
            null => null,
          },
        ),
      _note(TablerIcons.grip_horizontal, l10n.splitDragHint),
    ],
  );
  switch (picked) {
    case _SplitChoice.snap:
      if (gap != null) marks.moveSplit(page, gap);
    case _SplitChoice.reset:
      marks.resetSplit(page);
    case _SplitChoice.everywhere:
      marks.useSplitEverywhere(page, pageCount);
    case _SplitChoice.resetAll:
      marks.resetSplits();
    case _SplitChoice.stop:
      marks.toggleStop(page);
    case _SplitChoice.turnOff:
      onTurnOff?.call();
    case null:
      break;
  }
}

PopupMenuItem<_SplitChoice> _item(
  _SplitChoice value,
  IconData icon,
  String label, {
  String? hint,
  bool enabled = true,
}) => PopupMenuItem(
  value: value,
  enabled: enabled,
  height: hint == null ? 42 : 50,
  child: Opacity(
    opacity: enabled ? 1 : 0.4,
    child: Row(
      children: [
        AppIcon(icon, size: 17, color: EncoreColors.textTertiary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: EncoreText.sans(size: TextSize.callout)),
              if (hint != null)
                Text(
                  hint,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  ),
);

/// A line in the menu that isn't a choice: its heading, or a hint.
PopupMenuItem<_SplitChoice> _note(
  IconData icon,
  String text, {
  String? trailing,
  bool strong = false,
}) => PopupMenuItem(
  enabled: false,
  height: 36,
  child: Row(
    children: [
      AppIcon(icon, size: 14, color: EncoreColors.textMuted),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: EncoreText.sans(
            size: strong ? TextSize.callout : TextSize.caption,
            weight: strong ? FontWeight.w600 : FontWeight.w400,
            color: strong ? Colors.white : EncoreColors.textMuted,
          ),
        ),
      ),
      if (trailing != null)
        Text(
          trailing,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
    ],
  ),
);
