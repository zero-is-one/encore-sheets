import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Bottom of the reader's title dropdown in a setlist: the setlist's name
/// and position, its pieces (played ones checked, the open one in amber;
/// tapping another opens it), and Previous / Next (each dimmed and inert at
/// its end of the setlist).
class SetlistRunningOrder extends StatelessWidget {
  const SetlistRunningOrder({
    required this.setlist,
    required this.slot,
    required this.onPick,
    super.key,
  });

  final Setlist setlist;

  final int slot;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final l = setlist;
    final l10n = context.l10n;
    final entries = l.availableEntries;
    final index = entries.indexWhere((entry) => entry.slot == slot);
    void go(int i) {
      if (i >= 0 && i < entries.length && i != index) onPick(entries[i].slot);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
          child: Row(
            children: [
              const AppIcon(
                TablerIcons.playlist,
                size: 11,
                color: EncoreColors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.label(color: EncoreColors.amber),
                ),
              ),
              Text(
                l10n.scoreMenuPosition(slot + 1, l.scoreIds.length),
                style: EncoreText.sans(
                  size: 11,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ],
          ),
        ),
        for (final (i, entry) in entries.indexed)
          Tap(onTap: () => go(i), radius: 12, child: _row(entry, i, index)),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: _StepButton(
                label: l10n.runningOrderPrevious,
                semanticLabel: l10n.runningOrderPreviousPiece,
                icon: TablerIcons.chevron_left,
                onTap: index > 0 ? () => go(index - 1) : null,
              ),
            ),
            Expanded(
              child: _StepButton(
                label: l10n.runningOrderNext,
                semanticLabel: l10n.runningOrderNextPiece,
                icon: TablerIcons.chevron_right,
                primary: true,
                onTap: index < entries.length - 1 ? () => go(index + 1) : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(({int slot, Score score}) entry, int i, int index) {
    final done = i < index;
    final now = i == index;
    final color = now
        ? EncoreColors.amber
        : done
        ? EncoreColors.white(0.55)
        : Colors.white;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: now
            ? EncoreColors.amber.withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '${entry.slot + 1}',
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: 11,
                color: now ? color : EncoreColors.white(0.45),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.score.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: 13,
                weight: now ? FontWeight.w500 : FontWeight.w400,
                color: color,
              ),
            ),
          ),
          if (done) AppIcon(TablerIcons.check, size: 11, color: color),
          if (now) AppIcon(TablerIcons.volume, size: 11, color: color),
        ],
      ),
    );
  }
}

/// Previous or Next piece: 44px tall, the chevron on the side it moves
/// toward. [primary] (Next) is amber; Previous is a soft white. Without
/// [onTap] (at that end of the setlist) it's dimmed and ignores taps.
class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.label,
    required this.semanticLabel,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String label;

  /// What a screen reader says, e.g. "Next piece".
  final String semanticLabel;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = primary ? EncoreColors.ink : Colors.white;
    final glyph = AppIcon(icon, size: 14, color: fg);
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: 13,
        weight: primary ? FontWeight.w600 : FontWeight.w500,
        color: fg,
      ),
    );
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
            child: Tap(
              onTap: onTap,
              radius: 12,
              color: primary ? EncoreColors.amber : EncoreColors.white(0.07),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 6,
                  children: primary
                      ? [Flexible(child: text), glyph]
                      : [glyph, Flexible(child: text)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
