import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';
import 'library_search.dart';
import 'search_parts.dart';

/// The search popover's narrow layout (phones, narrow windows): past
/// searches as chips, then scores and setlists as cards in rows that
/// scroll sideways, so each kind keeps one short row.
class SearchCards extends StatelessWidget {
  const SearchCards({
    required this.found,
    required this.searching,
    required this.picks,
    super.key,
  });

  final LibrarySearch found;
  final bool searching;
  final SearchPicks picks;

  static const _rowHeight = 62.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 14),
      children: [
        if (found.recent.isNotEmpty) ...[
          _pad(
            SearchHeading(
              l10n.searchRecentSearches,
              action: searching ? null : l10n.commonClear,
              onAction: picks.onClearRecent,
            ),
          ),
          _row(height: 34, [
            for (final q in found.recent)
              _Chip(query: q, onTap: () => picks.onRecent(q)),
          ]),
          const SizedBox(height: 10),
        ],
        _pad(
          SearchHeading(
            searching ? l10n.toolbarScores : l10n.searchRecentScores,
          ),
        ),
        if (found.scores.isEmpty)
          _pad(SearchEmpty(l10n.searchNoMatches))
        else
          _row(height: _rowHeight, [
            for (final s in found.scores)
              SearchCard(
                leading: SizedBox(
                  width: 32,
                  child: ScoreCover(score: s, shadow: false),
                ),
                title: s.title,
                sub: s.composer,
                onTap: () => picks.onScore(s),
              ),
          ]),
        const SizedBox(height: 10),
        _pad(SearchHeading(l10n.setlistsTitle)),
        if (found.setlists.isEmpty)
          _pad(SearchEmpty(l10n.searchNoMatches))
        else
          _row(height: _rowHeight, [
            for (final l in found.setlists)
              SearchCard(
                leading: const SetlistTile(),
                title: l.name,
                sub: setlistSub(context, l),
                lit: l.active,
                onTap: () => picks.onSetlist(l),
              ),
          ]),
      ],
    );
  }

  static Widget _pad(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: child,
  );

  /// A row of [items] that scrolls sideways, 8px apart.
  static Widget _row(List<Widget> items, {required double height}) => SizedBox(
    height: height,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => items[i],
    ),
  );
}

/// A past search as a chip; tap to search it again.
class _Chip extends StatelessWidget {
  const _Chip({required this.query, required this.onTap});

  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 17,
    border: Border.all(color: EncoreColors.white(0.14)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            TablerIcons.history,
            size: 12,
            color: EncoreColors.white(0.45),
          ),
          const SizedBox(width: 6),
          Text(
            query,
            style: EncoreText.sans(size: 13, color: EncoreColors.white(0.85)),
          ),
        ],
      ),
    ),
  );
}
