import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'setlist_progress_bar.dart';

/// Bottom of the reader's title dropdown in a setlist: the setlist's name
/// and position, a progress bar, the pieces around the open one (played
/// ones checked, the open one in amber; tapping another opens it; "Show
/// all" lists the rest), and Previous / Next, where Next names the piece it
/// opens (each dimmed and inert at its end of the setlist).
class SetlistRunningOrder extends StatefulWidget {
  const SetlistRunningOrder({
    required this.setlist,
    required this.slot,
    required this.onPick,
    super.key,
  });

  final Setlist setlist;

  final int slot;
  final ValueChanged<int> onPick;

  /// Rows shown before "Show all": the piece before the open one and the
  /// ones after it.
  static const window = 4;

  @override
  State<SetlistRunningOrder> createState() => _SetlistRunningOrderState();
}

class _SetlistRunningOrderState extends State<SetlistRunningOrder> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l = widget.setlist;
    final l10n = context.l10n;
    final entries = l.availableEntries;
    final index = entries.indexWhere((entry) => entry.slot == widget.slot);
    void go(int i) {
      if (i >= 0 && i < entries.length && i != index) {
        widget.onPick(entries[i].slot);
      }
    }

    const window = SetlistRunningOrder.window;
    // Folding only pays when it hides more than the toggle row costs.
    final folds = entries.length > window + 1;
    final start = !folds || _all
        ? 0
        : (index - 1).clamp(0, entries.length - window);
    final end = !folds || _all ? entries.length : start + window;
    final rows = [
      for (var i = start; i < end; i++)
        Tap(
          onTap: () => go(i),
          radius: 10,
          child: _row(entries[i], i, index),
        ),
    ];
    final hasNext = index < entries.length - 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.name.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.label(color: EncoreColors.amber),
              ),
            ),
            Text(
              l10n.scoreMenuPosition(widget.slot + 1, l.scoreIds.length),
              style: EncoreText.sans(
                size: 11,
                color: EncoreColors.white(0.6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SetlistProgressBar(count: entries.length, index: index),
        const SizedBox(height: 12),
        if (_all && entries.length > 8)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: SingleChildScrollView(child: Column(children: rows)),
          )
        else
          ...rows,
        if (folds)
          SizedBox(
            height: 36,
            child: Tap(
              onTap: () => setState(() => _all = !_all),
              radius: 10,
              child: Center(
                child: Text(
                  _all
                      ? l10n.runningOrderShowFewer
                      : l10n.runningOrderShowAll(entries.length),
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.6),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Row(
          spacing: 8,
          children: [
            _StepButton(
              semanticLabel: l10n.runningOrderPreviousPiece,
              icon: TablerIcons.chevron_left,
              onTap: index > 0 ? () => go(index - 1) : null,
            ),
            Expanded(
              child: _StepButton(
                label: hasNext
                    ? l10n.runningOrderNextTitle(entries[index + 1].score.title)
                    : l10n.runningOrderNext,
                semanticLabel: l10n.runningOrderNextPiece,
                icon: TablerIcons.chevron_right,
                primary: true,
                onTap: hasNext ? () => go(index + 1) : null,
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
        ? EncoreColors.white(0.6)
        : Colors.white;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: now
            ? EncoreColors.amber.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '${entry.slot + 1}',
              style: EncoreText.sans(
                size: 11,
                color: now || done ? color : EncoreColors.white(0.55),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              entry.score.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: 13,
                weight: now ? FontWeight.w600 : FontWeight.w400,
                color: color,
              ),
            ),
          ),
          if (done) AppIcon(TablerIcons.check, size: 11, color: color),
          if (now)
            Text(
              context.l10n.runningOrderNow,
              style: EncoreText.sans(
                size: 10.5,
                weight: FontWeight.w600,
                color: color,
              ),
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
    final glyph = AppIcon(icon, size: 15, color: fg);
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
              radius: 12,
              color: primary ? EncoreColors.amber : EncoreColors.white(0.08),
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
                                size: 13,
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
