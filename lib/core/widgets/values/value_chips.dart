import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../theme/encore_colors.dart';
import '../../theme/encore_theme.dart';
import '../color_dot.dart';
import '../encore_widgets.dart';

/// A picked value with a ✕ that takes it out. [part] ("2 of 5") marks one
/// only some of the edited scores have: outlined, dashed, and [onTap]
/// gives it to all. [armed] outlines it red: the next Backspace takes it.
class ValueChip extends StatelessWidget {
  const ValueChip({
    required this.value,
    required this.onRemove,
    this.part,
    this.onTap,
    this.giveToAll,
    this.accent = false,
    this.armed = false,
    this.dot,
    super.key,
  });

  /// A colored dot before the value (its category's color).
  final Color? dot;

  final String value;
  final VoidCallback onRemove;
  final String? part;
  final VoidCallback? onTap;

  /// Tooltip over a [part] chip ("Give to all 5").
  final String? giveToAll;
  final bool accent;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final partial = part != null;
    final fg = accent && !partial ? EncoreColors.amber : Colors.white;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        if (dot case final c?)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: ColorDot(color: c),
          ),
        Text(
          value,
          style: EncoreText.sans(size: TextSize.footnote, color: fg),
        ),
        if (part case final p?)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Text(
              p,
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        Tooltip(
          message: context.l10n.importOptionsRemoveValue(value),
          child: Tap(
            onTap: onRemove,
            radius: 12,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AppIcon(
                TablerIcons.x,
                size: 11,
                color: fg.withValues(alpha: 0.6),
              ),
            ),
          ),
        ),
      ],
    );
    final body = Container(
      height: 32,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
      decoration: BoxDecoration(
        color: partial
            ? Colors.transparent
            : accent
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(16),
        border: armed ? Border.all(color: EncoreColors.rose, width: 1.5) : null,
      ),
      child: row,
    );
    if (!partial) return body;
    return Tooltip(
      message: giveToAll ?? '',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: DashedBox(
          radius: 16,
          color: EncoreColors.iconFaint,
          child: body,
        ),
      ),
    );
  }
}

/// "+470", after the first chips of very many: how many more there are.
/// [onTap] shows more of them (null: it only says so).
class MoreValuesButton extends StatelessWidget {
  const MoreValuesButton({required this.count, this.onTap, super.key});

  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = Container(
      height: 32,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(
        context.l10n.searchMorePills(count),
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textSecondary,
        ),
      ),
    );
    return IntrinsicWidth(
      child: onTap == null
          ? label
          : Tap(onTap: onTap, radius: 16, child: label),
    );
  }
}

/// The outlined "+ Add" pill that starts adding values.
class AddValueButton extends StatelessWidget {
  const AddValueButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 16,
    border: Border.all(color: EncoreColors.iconFaint),
    child: Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          AppIcon(
            TablerIcons.plus,
            size: 11,
            color: EncoreColors.textSecondary,
          ),
          Text(
            context.l10n.detailsFieldEmpty,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}

/// A suggested value, sky blue with a sparkle, saying [why] small after
/// it ("in the name"). Tapping adds it.
class HintChip extends StatelessWidget {
  const HintChip({
    required this.value,
    required this.why,
    required this.onTap,
    super.key,
  });

  final String value;
  final String why;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 15,
    color: EncoreColors.sky.withValues(alpha: 0.08),
    border: Border.all(color: EncoreColors.sky.withValues(alpha: 0.45)),
    child: Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          const AppIcon(
            TablerIcons.sparkles,
            size: 12,
            color: EncoreColors.sky,
          ),
          Text(value, style: EncoreText.sans(size: TextSize.footnote)),
          Text(
            why,
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textMuted,
            ),
          ),
        ],
      ),
    ),
  );
}
