import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';

/// A boxed group of rows on the Display card, with a small heading and an
/// optional [trailing] widget beside it.
class DisplaySection extends StatelessWidget {
  const DisplaySection({
    required this.label,
    required this.children,
    this.trailing,
    this.onHeaderTap,
    super.key,
  });

  final String label;
  final Widget? trailing;

  /// Makes the heading tappable (a collapsible section).
  final VoidCallback? onHeaderTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final header = SizedBox(
      height: 32,
      child: Row(
        children: [
          Expanded(child: Text(label, style: EncoreText.label(size: 11))),
          ?trailing,
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onHeaderTap case final tap?)
            Tap(onTap: tap, radius: 8, child: header)
          else
            header,
          for (final c in children) ...[
            Divider(height: 1, color: EncoreColors.white(0.06)),
            c,
          ],
        ],
      ),
    );
  }
}

/// A label on the left with a control filling the rest of the row.
class DisplayRow extends StatelessWidget {
  const DisplayRow({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(label, style: EncoreText.sans(size: 14)),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// A title (and optional subtitle) with a switch, for the Display card.
class DisplaySwitchRow extends StatelessWidget {
  const DisplaySwitchRow({
    required this.title,
    required this.value,
    required this.onTap,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: EncoreText.sans(size: 14)),
                  if (subtitle case final s?)
                    Text(
                      s,
                      style: EncoreText.sans(
                        size: 11.5,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            EncoreSwitch(value: value, onTap: onTap),
          ],
        ),
      ),
    );
  }
}

/// An amber slider with a value readout on its right.
class DisplaySlider extends StatelessWidget {
  const DisplaySlider({
    required this.value,
    required this.min,
    required this.max,
    required this.readout,
    required this.onChanged,
    this.divisions,
    super.key,
  });

  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String readout;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SliderTheme(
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
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            readout,
            textAlign: TextAlign.end,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
          ),
        ),
      ],
    );
  }
}

/// Paper tones as small swatches; the chosen one is ringed in amber.
class PaperPicker extends StatelessWidget {
  const PaperPicker({required this.paper, required this.onPaper, super.key});

  final Paper paper;
  final ValueChanged<Paper> onPaper;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 10,
      children: [
        for (final p in Paper.values)
          Semantics(
            button: true,
            selected: p == paper,
            label: '${p.name[0].toUpperCase()}${p.name.substring(1)} paper',
            child: Tap(
              onTap: () => onPaper(p),
              radius: 10,
              border: Border.all(
                color: p == paper
                    ? EncoreColors.amber
                    : EncoreColors.white(0.12),
                width: 2,
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Container(
                  width: 44,
                  height: 30,
                  decoration: BoxDecoration(
                    color: p.color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Center(
                    child: Text(
                      '♩',
                      style: EncoreText.serif(
                        size: 15,
                        color: p == Paper.night
                            ? const Color(0xFFE5E5E5)
                            : const Color(0xFF262626),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
