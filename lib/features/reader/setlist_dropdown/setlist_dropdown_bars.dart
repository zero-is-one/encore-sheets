import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';
import '../browse/list_popover_panel.dart';
import '../browse/row_menu_parts.dart';
import '../browse/select_bar.dart';

/// Where "Move to…" puts the selected pieces.
enum SetlistMove { next, start, end }

/// The frosted bar along the bottom of the title dropdown, as the
/// Scores and Setlists popovers have for their select bars.
class _Bar extends StatelessWidget {
  const _Bar({required this.child, this.above});

  final Widget child;

  /// A thin line over [child] (the progress).
  final Widget? above;

  @override
  Widget build(BuildContext context) => FrostedPanel(
    radius: 14,
    padding: const EdgeInsets.all(6),
    borderColor: EncoreColors.border,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (above case final above?)
          Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 8), child: above),
        SizedBox(height: 44, child: child),
      ],
    ),
  );
}

/// Previous and Next piece, at the bottom of the title dropdown. Next
/// names the piece it opens ([nextTitle]); each is dimmed and inert at its
/// end of the setlist (its callback null). [progress] is over them.
class SetlistStepBar extends StatelessWidget {
  const SetlistStepBar({
    required this.nextTitle,
    required this.onPrevious,
    required this.onNext,
    this.progress,
    super.key,
  });

  /// Room a list leaves for the bar with its [progress] line, 16 high.
  static const spaceWithProgress = ListPopoverPanel.defaultFooterSpace + 16;

  final Widget? progress;
  final String? nextTitle;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final next = nextTitle;
    return _Bar(
      above: progress,
      child: Row(
        spacing: 6,
        children: [
          _StepButton(
            semanticLabel: l10n.runningOrderPreviousPiece,
            icon: TablerIcons.chevron_left,
            onTap: onPrevious,
          ),
          Expanded(
            child: _StepButton(
              label: next == null
                  ? l10n.runningOrderNext
                  : l10n.runningOrderNextTitle(next),
              semanticLabel: l10n.runningOrderNextPiece,
              icon: TablerIcons.chevron_right,
              primary: true,
              onTap: onNext,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bar shown while pieces are selected: Move to…, Add to setlist, Edit
/// details and Remove (from the setlist, with Undo). The first two get
/// their button's screen rect, to anchor their menu.
class SetlistPieceSelectBar extends StatelessWidget {
  const SetlistPieceSelectBar({
    required this.onMove,
    required this.onAddTo,
    required this.onEdit,
    required this.onRemove,
    super.key,
  });

  final ValueChanged<Rect> onMove;
  final ValueChanged<Rect> onAddTo;
  final VoidCallback onEdit;

  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _Bar(
      child: Row(
        children: [
          Expanded(
            child: Builder(
              builder: (context) => SelectBarAction(
                icon: TablerIcons.arrows_move_vertical,
                label: l10n.setlistMoveTo,
                onTap: () => onMove(rectOf(context)),
              ),
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) => SelectBarAction(
                icon: TablerIcons.playlist_add,
                label: l10n.setlistAddTo,
                onTap: () => onAddTo(rectOf(context)),
              ),
            ),
          ),
          Expanded(
            child: SelectBarAction(
              icon: TablerIcons.pencil,
              label: l10n.commonEdit,
              onTap: onEdit,
            ),
          ),
          Expanded(
            child: SelectBarAction(
              icon: TablerIcons.playlist_x,
              label: l10n.commonRemove,
              color: EncoreColors.rose,
              onTap: onRemove,
            ),
          ),
        ],
      ),
    );
  }
}

/// The "Move to…" menu: right after the open piece, to the start, or to
/// the end of the running order.
class SetlistMoveMenu extends StatelessWidget {
  const SetlistMoveMenu({required this.onMove, super.key});

  static const width = 240.0;
  static const height = 3 * 44.0 + 16;

  final ValueChanged<SetlistMove> onMove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RowMenuItem(
            icon: TablerIcons.player_track_next,
            label: l10n.setlistMovePlayNext,
            onTap: () => onMove(SetlistMove.next),
          ),
          RowMenuItem(
            icon: TablerIcons.arrow_bar_to_up,
            label: l10n.setlistMoveToStart,
            onTap: () => onMove(SetlistMove.start),
          ),
          RowMenuItem(
            icon: TablerIcons.arrow_bar_to_down,
            label: l10n.setlistMoveToEnd,
            onTap: () => onMove(SetlistMove.end),
          ),
        ],
      ),
    );
  }
}

/// Previous or Next piece: 44px tall, the chevron on the side it moves
/// toward. [primary] (Next) is amber and carries a [label]; Previous is a
/// square soft-white chevron. Without [onTap] (at that end of the setlist)
/// it's dimmed and ignores taps.
class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.semanticLabel,
    required this.icon,
    required this.onTap,
    this.label,
    this.primary = false,
  });

  final String? label;

  /// What a screen reader says, e.g. "Next piece".
  final String semanticLabel;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = primary ? EncoreColors.ink : Colors.white;
    final glyph = AppIcon(icon, size: 15, color: fg, directional: true);
    final text = label;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Opacity(
          opacity: enabled ? 1 : 0.35,
          child: SizedBox(
            height: 44,
            width: text == null ? 44 : null,
            child: Tap(
              onTap: onTap,
              radius: 10,
              color: primary ? EncoreColors.amber : EncoreColors.fillRaised,
              child: text == null
                  ? Center(child: glyph)
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 6,
                        children: [
                          Flexible(
                            child: Text(
                              text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EncoreText.sans(
                                size: TextSize.callout,
                                weight: FontWeight.w600,
                                color: fg,
                              ),
                            ),
                          ),
                          glyph,
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
