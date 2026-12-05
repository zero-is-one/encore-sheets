import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// The frame of a tool's options beside the rail: a column of [children],
/// scrolling when the window is short.
class OptionsPanel extends StatelessWidget {
  const OptionsPanel({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tall = MediaQuery.sizeOf(context).height;
    return FrostedPanel(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 300,
          maxHeight: math.max(200, tall - 140),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// A small label over a group of options.
class OptionLabel extends StatelessWidget {
  const OptionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Text(
      text,
      style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
    ),
  );
}

/// A hint line in a tool's options.
class OptionHint extends StatelessWidget {
  const OptionHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      text,
      style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.8)),
    ),
  );
}

/// A compact chip: lit amber when [on]. Its [label] can be set in [style].
class OptionChip extends StatelessWidget {
  const OptionChip({
    required this.label,
    required this.on,
    required this.onTap,
    this.style,
    super.key,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final fg = on ? EncoreColors.ink : Colors.white;
    final base = EncoreText.sans(size: 12.5, weight: FontWeight.w600);
    return Semantics(
      selected: on,
      button: true,
      child: SizedBox(
        height: 32,
        child: Tap(
          onTap: onTap,
          radius: 8,
          color: on ? EncoreColors.amber : EncoreColors.white(0.07),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                maxLines: 1,
                style: (style ?? base).copyWith(color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of several [labels]; [selected] is lit.
class OptionChoices extends StatelessWidget {
  const OptionChoices({
    required this.labels,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (i, l) in labels.indexed)
        OptionChip(label: l, on: i == selected, onTap: () => onSelect(i)),
    ],
  );
}

/// A row of colour swatches; with [none], a first swatch for no colour
/// (null).
class OptionColors extends StatelessWidget {
  const OptionColors({
    required this.colors,
    required this.selected,
    required this.onPick,
    this.none,
    super.key,
  });

  final List<Color> colors;
  final Color? selected;
  final ValueChanged<Color?> onPick;

  /// The no-colour swatch's tooltip, when it's offered.
  final String? none;

  @override
  Widget build(BuildContext context) {
    Widget dot(Color? c) {
      final on = c == selected;
      return GestureDetector(
        onTap: () => onPick(c),
        behavior: HitTestBehavior.opaque,
        child: SizedBox.square(
          dimension: 32,
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c,
                border: Border.all(
                  color: on ? Colors.white : EncoreColors.white(0.3),
                  width: on ? 2 : 1,
                ),
              ),
              child: c == null
                  ? AppIcon(
                      TablerIcons.ban,
                      size: 14,
                      color: EncoreColors.white(0.6),
                    )
                  : null,
            ),
          ),
        ),
      );
    }

    return Wrap(
      children: [
        if (none case final n?) Tooltip(message: n, child: dot(null)),
        for (final c in colors) dot(c),
      ],
    );
  }
}

/// A labelled slider from [min] to [max] showing its value, spread so
/// small values get more of the track (sizes run 1 to hundreds).
class OptionSlider extends StatelessWidget {
  const OptionSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.percent = false,
    this.curved = true,
    this.step = 0.5,
    super.key,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  /// Shows the value as a percentage (opacity).
  final bool percent;

  /// Values snap to multiples of this.
  final double step;

  /// Squares the track so small values are easier to pick.
  final bool curved;

  double _toTrack(double v) {
    final f = ((v - min) / (max - min)).clamp(0.0, 1.0);
    return curved ? math.sqrt(f) : f;
  }

  double _fromTrack(double t) => min + (max - min) * (curved ? t * t : t);

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final shown = percent
        ? NumberFormat.percentPattern(locale).format(value)
        : NumberFormat(value < 10 ? '0.#' : '0', locale).format(value);
    return Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              activeTrackColor: EncoreColors.amber,
              thumbColor: EncoreColors.amber,
              inactiveTrackColor: EncoreColors.white(0.15),
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: _toTrack(value),
              semanticFormatterCallback: (_) => shown,
              onChanged: (t) => onChanged(
                ((_fromTrack(t) / step).round() * step).clamp(min, max),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            shown,
            textAlign: TextAlign.end,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
          ),
        ),
      ],
    );
  }
}
