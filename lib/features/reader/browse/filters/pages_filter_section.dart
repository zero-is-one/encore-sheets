import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import 'filter_choices.dart';
import 'pages_filter.dart';

/// "Up to 5 pages", "Over 10 pages" or "4–12 pages": the Pages filter's
/// chip.
String pagesFilterLabel(AppLocalizations l10n, PagesFilter f) {
  if (f.isRange) return l10n.browseFilterPagesBetween(f.min!, f.max!);
  return f.max != null
      ? l10n.browseFilterPagesUpTo(f.max!)
      : l10n.browseFilterPagesOver(f.over!);
}

String _short(AppLocalizations l10n, PagesFilter f) => f.max != null
    ? l10n.browseFilterPagesUpToShort(f.max!)
    : l10n.browseFilterPagesOverShort(f.over!);

/// The Pages section of the Scores and Setlists Filters panels: quick
/// [bands] as segments, then Range…, which shows a slider from 0 to
/// [longest] pages. Tapping the chosen segment clears the filter.
class PagesFilterSection extends StatelessWidget {
  const PagesFilterSection({
    required this.value,
    required this.bands,
    required this.longest,
    required this.onChange,
    super.key,
  });

  final PagesFilter? value;
  final List<PagesFilter> bands;

  /// The slider's upper end, in pages.
  final int longest;
  final ValueChanged<PagesFilter?> onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = value;
    final range = v != null && v.isRange;
    return FilterSection(
      title: l10n.browseFilterPages,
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
                onChange(range ? null : PagesFilter.between(0, longest));
              } else {
                onChange(o == v ? null : o as PagesFilter);
              }
            },
          ),
          if (range) ...[
            const SizedBox(height: 10),
            Text(
              pagesFilterLabel(l10n, v),
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w500,
                color: EncoreColors.amber,
              ),
            ),
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                activeTrackColor: EncoreColors.amber,
                inactiveTrackColor: EncoreColors.fillStrong,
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
                  PagesFilter.between(r.start.round(), r.end.round()),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
