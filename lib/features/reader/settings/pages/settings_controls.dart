import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// Chips for picking one of [options]; the chosen one is amber.
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    required this.options,
    required this.selected,
    required this.label,
    required this.onSelect,
    super.key,
  });

  final List<T> options;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          SizedBox(
            height: 34,
            child: Tap(
              onTap: () => onSelect(o),
              radius: 17,
              color: o == selected
                  ? EncoreColors.amber.withValues(alpha: 0.16)
                  : EncoreColors.white(0.06),
              border: Border.all(
                color: o == selected
                    ? EncoreColors.amber
                    : EncoreColors.white(0.1),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (o == selected) ...[
                      const AppIcon(
                        TablerIcons.check,
                        size: 11,
                        color: EncoreColors.amber,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label(o),
                      style: EncoreText.sans(
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: o == selected
                            ? EncoreColors.amber
                            : EncoreColors.white(0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A labelled amber slider with its value at the right, for settings rows.
class SettingsSlider extends StatelessWidget {
  const SettingsSlider({
    required this.label,
    required this.value,
    required this.valueLabel,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    super.key,
  });

  final String label;
  final double value;
  final String valueLabel;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: EncoreText.sans(size: 14))),
              Text(
                valueLabel,
                style: EncoreText.sans(
                  size: 13,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: EncoreColors.amber,
              thumbColor: EncoreColors.amber,
              inactiveTrackColor: EncoreColors.white(0.15),
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// Muted explanatory text under a settings group.
class SettingsNote extends StatelessWidget {
  const SettingsNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
    child: Text(
      text,
      style: EncoreText.sans(size: 12, color: EncoreColors.white(0.45)),
    ),
  );
}

/// Section label and content inside a settings page, outside a group box.
class SettingsBlock extends StatelessWidget {
  const SettingsBlock({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            title,
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
        ),
        child,
      ],
    ),
  );
}
