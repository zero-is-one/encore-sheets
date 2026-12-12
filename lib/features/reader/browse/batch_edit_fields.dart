import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// One row of the batch Edit details panel, styled like the score details'
/// Properties rows: icon, label, the editor, then an optional [trailing].
class BatchField extends StatelessWidget {
  const BatchField({
    required this.icon,
    required this.label,
    required this.child,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String label;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 48),
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 22,
          child: AppIcon(icon, size: 13, color: EncoreColors.textTertiary),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(child: child),
        if (trailing case final trailing?) ...[
          const SizedBox(width: 8),
          trailing,
        ],
      ],
    ),
  );
}

/// Tappable scale of [max] marks; tapping the current value clears it.
/// [mixed] (the scores differ, none tapped yet) adds a "Mixed" note.
class BatchScale extends StatelessWidget {
  const BatchScale({
    required this.value,
    required this.max,
    required this.mixed,
    required this.onChanged,
    required this.mark,
    super.key,
  });

  final int value;
  final int max;
  final bool mixed;
  final ValueChanged<int> onChanged;
  final Widget Function(bool on) mark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= max; i++)
        Tap(
          onTap: () => onChanged(value == i ? 0 : i),
          radius: 6,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: mark(!mixed && i <= value),
          ),
        ),
      if (mixed) ...[
        const SizedBox(width: 8),
        Text(
          context.l10n.browseMixed,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
      ],
    ],
  );
}
