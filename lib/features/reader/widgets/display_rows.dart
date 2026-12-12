import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Height of a [DisplaySegments] or [DisplayInfo], so a row keeps its size
/// whichever of the two it shows.
const double displayRowHeight = 40;

/// Height of a Display card row's heading line, chip or no chip.
const double displayHeadingHeight = 22;

/// A labelled row on the Display card: a small caps heading with an
/// optional [note] at its right, above [child]. The note takes one line, so
/// the card never changes height as it comes and goes. On a score's own
/// card, [status] (whether it overrides the row) follows the heading and
/// [action] ends the line.
class DisplayRow extends StatelessWidget {
  const DisplayRow({
    required this.label,
    required this.child,
    this.note,
    this.status,
    this.action,
    super.key,
  });

  final String label;
  final String? note;
  final Widget? status;
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: displayHeadingHeight,
          child: Row(
            children: [
              Text(label, style: EncoreText.label()),
              if (status case final s?) ...[const SizedBox(width: 8), s],
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  note ?? '',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
              if (action case final a?) ...[const SizedBox(width: 8), a],
            ],
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

/// Label segments, equal width unless [flex] gives each its share, the
/// [selected] one amber like the view tiles. [selected] -1 lights none (a
/// choice made in Settings that has no segment here).
class DisplaySegments extends StatelessWidget {
  const DisplaySegments({
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.flex,
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  /// Each segment's share of the width; null for equal shares.
  final List<int>? flex;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: displayRowHeight,
      child: Row(
        spacing: 6,
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(flex: flex?[i] ?? 1, child: _segment(i)),
        ],
      ),
    );
  }

  Widget _segment(int i) {
    final on = i == selected;
    return Semantics(
      button: true,
      selected: on,
      child: Tap(
        onTap: () => onSelect(i),
        radius: 10,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.fill,
        border: Border.all(
          color: on
              ? EncoreColors.amber.withValues(alpha: 0.5)
              : Colors.transparent,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              labels[i],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w500,
                color: on ? EncoreColors.amber : EncoreColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// In place of [DisplaySegments] when the view decides: one line saying
/// what happens, with an optional [action] link at the end.
class DisplayInfo extends StatelessWidget {
  const DisplayInfo({
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: displayRowHeight,
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: EncoreColors.fillFaint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          AppIcon(icon, size: 15, color: EncoreColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textSecondary,
              ),
            ),
          ),
          if (action case final a?)
            TextButton(
              onPressed: onAction,
              child: Text(
                a,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.amber,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
