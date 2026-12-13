import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'mark_choice.dart';
import 'panel_parts.dart';

/// Everything a tap on a button can do, in one list: "Go somewhere" (the
/// jumps: Repeat, D.S., D.C., To Coda, Go to) then "Do something" (every
/// action). Used by the menu on an empty spot and by a card's Change.
/// [selected] is lit.
class ActionPicker extends StatelessWidget {
  const ActionPicker({required this.onPick, this.selected, super.key});

  final ValueChanged<MarkChoice> onPick;
  final MarkChoice? selected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, box) {
        // Five jumps to a row; actions three to a row (two when narrow).
        final w = box.maxWidth;
        final perRow = w < 300 ? 2 : 3;
        final jumpW = (w - 4 * 6) / 5;
        final actionW = (w - (perRow - 1) * 6) / perRow;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelLabel(l10n.marksGoSomewhere),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in LinkTile.values)
                  SizedBox(
                    width: jumpW,
                    child: _JumpTile(
                      tile: t,
                      on: selected == JumpChoice(t),
                      onTap: () => onPick(JumpChoice(t)),
                    ),
                  ),
              ],
            ),
            PanelLabel(l10n.marksDoSomething),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final a in pickableActions)
                  SizedBox(
                    width: actionW,
                    child: _ActionTile(
                      icon: a.icon,
                      label: a.label(l10n),
                      on: selected == ActionChoice(a),
                      onTap: () => onPick(ActionChoice(a)),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// A jump: icon over its short name; where it lands is its tooltip.
class _JumpTile extends StatelessWidget {
  const _JumpTile({required this.tile, required this.on, required this.onTap});

  final LinkTile tile;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Tap(
      onTap: onTap,
      tooltip: tile.hint(l10n),
      radius: 12,
      selected: on,
      color: on
          ? EncoreColors.amber.withValues(alpha: 0.18)
          : EncoreColors.fill,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(tile.icon, size: 18, color: EncoreColors.amber),
            const SizedBox(height: 5),
            Text(
              tile.label(l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.caption,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An action: icon and name on one line.
class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 11,
    selected: on,
    color: on ? EncoreColors.sky.withValues(alpha: 0.18) : EncoreColors.fill,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          AppIcon(icon, size: 15, color: EncoreColors.sky),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
