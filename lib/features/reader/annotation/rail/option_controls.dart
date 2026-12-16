import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'option_parts.dart';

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
      color: EncoreColors.fillRaised,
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
                        size: TextSize.footnote,
                        weight: i == selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: i == selected
                            ? EncoreColors.ink
                            : EncoreColors.textPrimary,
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
        color: EncoreColors.fillRaised,
        child: SizedBox.square(
          dimension: 26,
          child: Center(
            child: AppIcon(icon, size: 12, color: EncoreColors.textSecondary),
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
                        size: TextSize.callout,
                        color: EncoreColors.textPrimary,
                      ),
                    ),
                    if (hint case final h?)
                      Text(
                        h,
                        style: EncoreText.sans(
                          size: TextSize.caption,
                          color: EncoreColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // The row takes the tap; the switch only shows the state.
              EncoreSwitch(value: value, onTap: onTap, standalone: false),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The boxed tray a tool's settings button opens (the stamps card's size,
/// opacity and color; the Shapes options' opacity and color).
class OptionTray extends StatelessWidget {
  const OptionTray({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    decoration: BoxDecoration(
      color: EncoreColors.fillFaint,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: EncoreColors.divider),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    ),
  );
}

/// Width of an [OptionTray] row's label, so the rows line up.
const _trayLabelWidth = 58.0;

TextStyle _trayLabel() =>
    EncoreText.sans(size: TextSize.footnote, color: EncoreColors.textTertiary);

/// A tray row: [label] with [child] filling the rest of the line.
class OptionRow extends StatelessWidget {
  const OptionRow({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: _trayLabelWidth,
        child: Text(label, style: _trayLabel()),
      ),
      Expanded(child: child),
    ],
  );
}

/// A tray row: [label], a slider with − and + buttons, and its value
/// [shown].
class OptionStepSlider extends StatelessWidget {
  const OptionStepSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.shown,
    required this.onChanged,
    this.name,
    super.key,
  });

  final String label;

  /// What the − and + buttons' tooltips call the setting, when [label]
  /// alone could be another one's.
  final String? name;
  final double value;
  final double min;
  final double max;
  final double step;
  final String shown;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: Row(
      children: [
        SizedBox(
          width: _trayLabelWidth,
          child: Text(label, style: _trayLabel()),
        ),
        OptionStepButton(
          icon: TablerIcons.minus,
          tooltip: context.l10n.optionStepDown(name ?? label),
          onTap: () => onChanged((value - step).clamp(min, max)),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              activeTrackColor: EncoreColors.amber,
              thumbColor: EncoreColors.amber,
              inactiveTrackColor: EncoreColors.fillStrong,
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
        OptionStepButton(
          icon: TablerIcons.plus,
          tooltip: context.l10n.optionStepUp(name ?? label),
          onTap: () => onChanged((value + step).clamp(min, max)),
        ),
        SizedBox(
          width: 38,
          child: Text(shown, textAlign: TextAlign.end, style: _trayLabel()),
        ),
      ],
    ),
  );
}

/// A tray row: [label] with the [OptionColors] swatches on the same line,
/// shrunk to fit when the line is short.
class OptionColorLine extends StatelessWidget {
  const OptionColorLine({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onPick,
    this.none,
    this.custom,
    this.customOpen = false,
    this.onCustom,
    super.key,
  });

  final String label;
  final List<Color> colors;
  final Color? selected;
  final ValueChanged<Color?> onPick;

  /// The no-color swatch's tooltip, when it's offered.
  final String? none;
  final String? custom;
  final bool customOpen;
  final VoidCallback? onCustom;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: Row(
      children: [
        SizedBox(
          width: _trayLabelWidth,
          child: Text(label, style: _trayLabel()),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: OptionColors(
              colors: colors,
              selected: selected,
              onPick: onPick,
              none: none,
              custom: custom,
              customOpen: customOpen,
              onCustom: onCustom,
              oneLine: true,
            ),
          ),
        ),
      ],
    ),
  );
}
