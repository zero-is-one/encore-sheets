import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'filters/filter_header_controls.dart';

/// What the Scores or Setlists popover shows when a search or filters
/// leave nothing: [title] ("No scores match “bach”"), the filters that
/// are on, and buttons to clear the search ([onClearSearch]) and the
/// filters ([onClearFilters]); each only when it applies. A sliver.
class NoMatches extends StatelessWidget {
  const NoMatches({
    required this.title,
    this.filters = const [],
    this.onClearSearch,
    this.onClearFilters,
    super.key,
  });

  final String title;
  final List<ActiveFilter> filters;
  final VoidCallback? onClearSearch;
  final VoidCallback? onClearFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            AppIcon(
              TablerIcons.search,
              size: 22,
              color: EncoreColors.textMuted,
            ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.subhead,
                weight: FontWeight.w600,
              ),
            ),
            if (filters.isNotEmpty)
              Text(
                l10n.browseNoMatchesFilters(
                  filters.map((f) => f.label).join(', '),
                ),
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textTertiary,
                ),
              ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onClearSearch case final clear?)
                  SoftButton(
                    label: l10n.browseClearSearch,
                    height: 40,
                    radius: 10,
                    fontSize: 13,
                    horizontal: 14,
                    onTap: clear,
                  ),
                if (onClearFilters case final clear?)
                  SoftButton(
                    label: l10n.browseClearFilters,
                    height: 40,
                    radius: 10,
                    fontSize: 13,
                    horizontal: 14,
                    onTap: clear,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
