import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// A segmented row of [labels], each an equal share of the width; the
/// [selected] one is filled amber.
class OptionSegments extends StatelessWidget {
  const OptionSegments({
    required this.labels,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.07),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      spacing: 2,
      children: [
        for (final (i, label) in labels.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == selected,
              label: label,
              excludeSemantics: true,
              child: SizedBox(
                height: 32,
                child: Tap(
                  onTap: () => onSelect(i),
                  radius: 8,
                  color: i == selected
                      ? EncoreColors.amber
                      : Colors.transparent,
                  child: Center(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: 12,
                        weight: i == selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: i == selected
                            ? EncoreColors.ink
                            : EncoreColors.white(0.8),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A small square − or + beside a slider, moving it one step.
class OptionStepButton extends StatelessWidget {
  const OptionStepButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      child: Tap(
        onTap: onTap,
        radius: 8,
        color: EncoreColors.white(0.07),
        child: SizedBox.square(
          dimension: 26,
          child: Center(
            child: AppIcon(icon, size: 12, color: EncoreColors.white(0.75)),
          ),
        ),
      ),
    );
    final tip = tooltip;
    return tip == null ? button : Tooltip(message: tip, child: button);
  }
}

/// A settings row: [label] (with a quieter [hint] under it) and a switch.
/// The whole row toggles.
class OptionSwitchRow extends StatelessWidget {
  const OptionSwitchRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.hint,
    super.key,
  });

  final String label;
  final String? hint;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: value,
    label: label,
    hint: hint,
    excludeSemantics: true,
    child: Tap(
      onTap: onTap,
      radius: 8,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: EncoreText.sans(
                        size: 13,
                        color: EncoreColors.white(0.95),
                      ),
                    ),
                    if (hint case final h?)
                      Text(
                        h,
                        style: EncoreText.sans(
                          size: 11,
                          color: EncoreColors.white(0.5),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // The row takes the tap; the switch only shows the state.
              IgnorePointer(
                child: EncoreSwitch(value: value, onTap: onTap),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
