import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../color/color_popup.dart';
import '../color/swatch.dart';
import 'option_controls.dart';

/// The frame of a tool's options beside the rail: a column of [children],
/// scrolling when the window is short.
class OptionsPanel extends StatelessWidget {
  const OptionsPanel({required this.children, this.width = 300, super.key});

  final List<Widget> children;

  /// The widest the column of [children] grows.
  final double width;

  @override
  Widget build(BuildContext context) {
    final tall = MediaQuery.sizeOf(context).height;
    return FrostedPanel(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: width,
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
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textTertiary,
      ),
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
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textPrimary,
      ),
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
    final base = EncoreText.sans(
      size: TextSize.footnote,
      weight: FontWeight.w600,
    );
    return Semantics(
      selected: on,
      button: true,
      child: SizedBox(
        height: 32,
        child: Tap(
          onTap: onTap,
          radius: 8,
          color: on ? EncoreColors.amber : EncoreColors.fillRaised,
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

/// A row of color swatches; with [none], a first swatch for no color
/// (null); with [onCustom], a last one that opens the color picker in a
/// popup.
class OptionColors extends StatelessWidget {
  const OptionColors({
    required this.colors,
    required this.selected,
    required this.onPick,
    this.none,
    this.onCustom,
    this.session,
    this.oneLine = false,
    super.key,
  });

  final List<Color> colors;
  final Color? selected;
  final ValueChanged<Color?> onPick;

  /// The no-color swatch's tooltip, when it's offered.
  final String? none;

  /// Takes the colors chosen in the color picker.
  final ValueChanged<Color>? onCustom;

  /// Gives the color picker Pick from page.
  final AnnotationSession? session;

  /// Keeps every swatch on one line instead of wrapping.
  final bool oneLine;

  @override
  Widget build(BuildContext context) {
    // Swatches sit flush: the hit area grows only into free space.
    Widget dot(Color c) => HitArea(
      child: Swatch(color: c, selected: c == selected, onTap: () => onPick(c)),
    );

    final swatches = [
      if (none case final n?)
        HitArea(
          child: _NoneSwatch(
            label: n,
            selected: selected == null,
            onTap: () => onPick(null),
          ),
        ),
      for (final c in colors) dot(c),
      if (onCustom case final change?)
        ColorPopupSwatch(
          color: selected,
          inRow: colors.any((c) => c == selected),
          onChanged: change,
          session: session,
        ),
    ];
    return oneLine
        ? Row(mainAxisSize: MainAxisSize.min, children: swatches)
        : Wrap(children: swatches);
  }
}

/// The first swatch of [OptionColors] when it offers no color: a struck
/// circle, ringed in white when [selected]. [label] is its tooltip.
class _NoneSwatch extends StatelessWidget {
  const _NoneSwatch({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox.square(
          dimension: 32,
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? Colors.white : EncoreColors.iconFaint,
                  width: selected ? 2 : 1,
                ),
              ),
              child: AppIcon(
                TablerIcons.ban,
                size: 14,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
        ),
      ),
    ),
  );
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
    this.nudge,
    super.key,
  });

  /// With a value, − and + buttons either side of the track move it by
  /// this much.
  final double? nudge;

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
    final l10n = context.l10n;
    final by = nudge;
    // Steps land on whole multiples of the nudge, as the slider's do.
    double stepped(int dir) {
      final n = by!;
      final at = (value / n).round() * n;
      final on = (at - value).abs() < n / 1000;
      final next = on || (dir > 0) == (at < value) ? at + dir * n : at;
      // Rounded again so steps of 0.05 don't drift.
      return ((next / n).round() * n).clamp(min, max);
    }

    return Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
        if (by != null)
          OptionStepButton(
            icon: TablerIcons.minus,
            tooltip: l10n.optionStepDown(label),
            onTap: () => onChanged(stepped(-1)),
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
              value: _toTrack(value),
              semanticFormatterCallback: (_) => shown,
              onChanged: (t) => onChanged(
                ((_fromTrack(t) / step).round() * step).clamp(min, max),
              ),
            ),
          ),
        ),
        if (by != null)
          OptionStepButton(
            icon: TablerIcons.plus,
            tooltip: l10n.optionStepUp(label),
            onTap: () => onChanged(stepped(1)),
          ),
        SizedBox(
          width: 44,
          child: Text(
            shown,
            textAlign: TextAlign.end,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}
