import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import 'filter_choices.dart';
import 'length_filter.dart';

/// "Up to 5 min", "Over 10 min" or "4–12 min": the Length filter's chip.
String lengthFilterLabel(AppLocalizations l10n, LengthFilter f) {
  if (f.isRange) return l10n.browseFilterMinutesBetween(f.min!, f.max!);
  return f.max != null
      ? l10n.browseFilterUpTo(f.max!)
      : l10n.browseFilterOver(f.over!);
}

String _short(AppLocalizations l10n, LengthFilter f) => f.max != null
    ? l10n.browseFilterUpToShort(f.max!)
    : l10n.browseFilterOverShort(f.over!);

/// The Length section of the Scores and Setlists Filters panels: quick
/// [bands] as segments, then Range…, which shows a slider from 0 to
/// [longest] minutes. Tapping the chosen segment clears the filter.
class LengthFilterSection extends StatelessWidget {
  const LengthFilterSection({
    required this.value,
    required this.bands,
    required this.longest,
    required this.onChange,
    super.key,
  });

  final LengthFilter? value;
  final List<LengthFilter> bands;

  /// The slider's upper end, in minutes.
  final int longest;
  final ValueChanged<LengthFilter?> onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = value;
    final range = v != null && v.isRange;
    return FilterSection(
      title: l10n.browseFilterDuration,
      stacked: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilterSegments<Object>(
            options: [
              for (final b in bands) (b, _short(l10n, b)),
              (#range, l10n.browseFilterRange),
            ],
            selected: range ? #range : v,
            onTap: (o) {
              if (o == #range) {
                onChange(range ? null : LengthFilter.between(0, longest));
              } else {
                onChange(o == v ? null : o as LengthFilter);
              }
            },
          ),
          if (range) ...[
            const SizedBox(height: 10),
            Text(
              lengthFilterLabel(l10n, v),
              style: EncoreText.sans(
                size: 12.5,
                weight: FontWeight.w500,
                color: EncoreColors.amber,
              ),
            ),
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                activeTrackColor: EncoreColors.amber,
                inactiveTrackColor: EncoreColors.white(0.15),
                thumbColor: Colors.white,
                overlayColor: EncoreColors.amber.withValues(alpha: 0.15),
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: RangeSlider(
                values: RangeValues(
                  v.min!.clamp(0, longest).toDouble(),
                  v.max!.clamp(0, longest).toDouble(),
                ),
                max: longest.toDouble(),
                divisions: longest,
                onChanged: (r) => onChange(
                  LengthFilter.between(r.start.round(), r.end.round()),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
