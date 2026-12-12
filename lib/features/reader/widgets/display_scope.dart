import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The two-way switch at the top of the Display card: All scores (the
/// defaults) or the open score. The score's side says whether it uses the
/// defaults or has options of its own, and how many rows it sets ([count]).
class DisplayScopeSwitch extends StatelessWidget {
  const DisplayScopeSwitch({
    required this.title,
    required this.scoreSide,
    required this.own,
    required this.count,
    required this.onScoreSide,
    super.key,
  });

  final String title;

  /// The score's side is chosen.
  final bool scoreSide;

  /// The score has options of its own.
  final bool own;

  /// The rows the score sets itself.
  final int count;

  final ValueChanged<bool> onScoreSide;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        spacing: 4,
        children: [
          _Side(
            title: l10n.displayScopeAll,
            hint: l10n.displayScopeAllHint,
            selected: !scoreSide,
            onTap: () => onScoreSide(false),
          ),
          _Side(
            title: title,
            hint: own ? l10n.displayScopeJustThis : l10n.displayScopeUsesAll,
            selected: scoreSide,
            amber: own,
            count: count,
            onTap: () => onScoreSide(true),
          ),
        ],
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({
    required this.title,
    required this.hint,
    required this.selected,
    required this.onTap,
    this.amber = false,
    this.count = 0,
  });

  final String title;
  final String hint;
  final bool selected;
  final bool amber;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = selected && amber;
    final titleColor = on
        ? EncoreColors.amber
        : selected
        ? Colors.white
        : EncoreColors.textSecondary;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Tap(
          onTap: onTap,
          radius: 10,
          color: !selected
              ? Colors.transparent
              : on
              ? EncoreColors.amber.withValues(alpha: 0.16)
              : EncoreColors.fillActive,
          border: on ? Border.all(color: EncoreColors.amber, width: 1.5) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.body,
                          weight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                    ),
                    if (count > 0) _CountBadge(count: count),
                  ],
                ),
                Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The amber number beside the score's title: the rows it sets itself.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.displayScopeCount(count),
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 18),
        height: 18,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: EncoreColors.amber,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          '$count',
          style: EncoreText.sans(
            size: TextSize.caption,
            weight: FontWeight.w700,
            color: EncoreColors.ink,
          ),
        ),
      ),
    );
  }
}

/// The switch row on the score's side: off, the score uses the defaults
/// and its rows are locked; on, it has options of its own.
class DisplayOwnSwitch extends StatelessWidget {
  const DisplayOwnSwitch({
    required this.title,
    required this.on,
    required this.onTap,
    super.key,
  });

  final String title;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      toggled: on,
      child: Tap(
        onTap: onTap,
        radius: 14,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.fillRaised,
        border: on
            ? Border.all(color: EncoreColors.amber.withValues(alpha: 0.75))
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      on ? l10n.displayOwnOn(title) : l10n.displayOwnOff(title),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.body,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      on ? l10n.displayOwnOnHint : l10n.displayOwnOffHint,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              ExcludeSemantics(
                child: EncoreSwitch(value: on, onTap: onTap),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
