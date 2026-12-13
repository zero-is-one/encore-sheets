import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Which side of the leader's tablet this one sits on, as two small
/// pictures: this tablet left of the leader's, or right of it.
class SidePicker extends StatelessWidget {
  const SidePicker({
    required this.leader,
    required this.right,
    required this.onPick,
    super.key,
  });

  /// The leader's device name, on its half of each picture.
  final String leader;

  /// This tablet sits on the right (shows the right-hand page).
  final bool right;
  final ValueChanged<bool> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      spacing: 10,
      children: [
        for (final r in [false, true])
          Expanded(
            child: _Option(
              leader: leader,
              mine: l10n.ensembleThisTablet,
              right: r,
              label: r ? l10n.ensembleOnTheRight : l10n.ensembleOnTheLeft,
              selected: right == r,
              onTap: () => onPick(r),
            ),
          ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.leader,
    required this.mine,
    required this.right,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String leader;
  final String mine;
  final bool right;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tablets = [_tablet(mine, ours: true), _tablet(leader, ours: false)];
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tap(
        onTap: onTap,
        radius: 12,
        color: selected ? EncoreColors.fillRaised : Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            spacing: 6,
            children: [
              Row(
                // Physical sides of the stand, in any reading direction.
                textDirection: TextDirection.ltr,
                spacing: 4,
                children: right ? tablets.reversed.toList() : tablets,
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected
                      ? EncoreColors.textPrimary
                      : EncoreColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tablet(String name, {required bool ours}) {
    final lit = ours && selected;
    return Expanded(
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: lit
              ? EncoreColors.amber.withValues(alpha: 0.16)
              : EncoreColors.fill,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: lit ? EncoreColors.amber : Colors.transparent,
            width: 2,
          ),
        ),
        child: Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: EncoreText.sans(
            size: TextSize.caption,
            weight: FontWeight.w600,
            color: lit ? EncoreColors.amber : EncoreColors.textMuted,
          ),
        ),
      ),
    );
  }
}
