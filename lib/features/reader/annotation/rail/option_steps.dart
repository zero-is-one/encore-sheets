import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';

/// A [label] over a slider that stops at each of [steps], named under its
/// stop; [selected] is shown beside the label and lit under the track. A
/// step's name can be tapped too.
class OptionSteps extends StatelessWidget {
  const OptionSteps({
    required this.label,
    required this.steps,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final String label;
  final List<String> steps;
  final int selected;
  final ValueChanged<int> onSelect;

  /// The track's inset from each side: the thumb's radius, so the end
  /// stops sit over the first and last names.
  static const _inset = 10.0;

  @override
  Widget build(BuildContext context) {
    final last = steps.length - 1;
    final quiet = EncoreText.sans(size: 12, color: EncoreColors.white(0.6));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Row(
            children: [
              Expanded(child: Text(label, style: quiet)),
              Text(
                steps[selected],
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.9),
                ),
              ),
            ],
          ),
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: EncoreColors.amber,
            thumbColor: EncoreColors.amber,
            inactiveTrackColor: EncoreColors.white(0.15),
            activeTickMarkColor: EncoreColors.ink.withValues(alpha: 0.6),
            inactiveTickMarkColor: EncoreColors.white(0.45),
            overlayShape: SliderComponentShape.noOverlay,
            padding: const EdgeInsets.symmetric(
              horizontal: _inset,
              vertical: 8,
            ),
          ),
          child: Slider(
            value: selected.toDouble(),
            max: last.toDouble(),
            divisions: last,
            semanticFormatterCallback: (v) => steps[v.round()],
            onChanged: (v) {
              final i = v.round();
              if (i != selected) onSelect(i);
            },
          ),
        ),
        SizedBox(
          height: 22,
          child: LayoutBuilder(
            builder: (context, box) {
              final span = box.maxWidth - 2 * _inset;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final (i, name) in steps.indexed)
                    _StepName(
                      name: name,
                      on: i == selected,
                      // The end names line up with the panel's edges; the
                      // others center under their stop.
                      x: i == 0 || i == last ? null : _inset + span * i / last,
                      end: i == last,
                      onTap: () => onSelect(i),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// One step's name under the track: at the left edge, the right edge when
/// [end], or centered on [x].
class _StepName extends StatelessWidget {
  const _StepName({
    required this.name,
    required this.on,
    required this.x,
    required this.end,
    required this.onTap,
  });

  final String name;
  final bool on;
  final double? x;
  final bool end;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Text(
          name,
          maxLines: 1,
          style: EncoreText.sans(
            size: 11,
            weight: on ? FontWeight.w600 : FontWeight.w400,
            color: on ? EncoreColors.amber : EncoreColors.white(0.45),
          ),
        ),
      ),
    );
    // The slider already reads out each step.
    final quiet = ExcludeSemantics(child: text);
    if (x case final at?) {
      return Positioned(
        left: at,
        top: 0,
        child: FractionalTranslation(
          translation: const Offset(-0.5, 0),
          child: quiet,
        ),
      );
    }
    return Positioned(
      left: end ? null : 0,
      right: end ? 0 : null,
      top: 0,
      child: quiet,
    );
  }
}
