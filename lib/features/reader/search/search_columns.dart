import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import 'library_search.dart';
import 'search_parts.dart';

/// The search popover's wide layout: past searches, scores and setlists in
/// three columns side by side, so all three show however short the popover
/// is dragged.
class SearchColumns extends StatelessWidget {
  const SearchColumns({
    required this.found,
    required this.searching,
    required this.picks,
    super.key,
  });

  final LibrarySearch found;

  /// Something is typed: the columns list matches, not recent items.
  final bool searching;
  final SearchPicks picks;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final divider = Container(
      width: 1,
      margin: const EdgeInsets.symmetric(vertical: 12),
      color: EncoreColors.white(0.07),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _Column(
            heading: SearchHeading(
              l10n.searchRecentSearches,
              action: found.recent.isEmpty || searching
                  ? null
                  : l10n.commonClear,
              onAction: picks.onClearRecent,
            ),
            empty: searching ? null : l10n.searchNoRecent,
            children: [
              for (final q in found.recent)
                RecentSearchRow(
                  query: q,
                  onTap: () => picks.onRecent(q),
                  onRemove: () => picks.onRemoveRecent(q),
                ),
            ],
          ),
        ),
        divider,
        Expanded(
          child: _Column(
            heading: SearchHeading(
              searching ? l10n.toolbarScores : l10n.searchRecentScores,
            ),
            empty: l10n.searchNoMatches,
            children: [
              for (final s in found.scores)
                SearchRow.score(s, onTap: () => picks.onScore(s)),
            ],
          ),
        ),
        divider,
        Expanded(
          child: _Column(
            heading: SearchHeading(l10n.setlistsTitle),
            empty: l10n.searchNoMatches,
            children: [
              for (final l in found.setlists)
                SearchRow(
                  leading: const SetlistTile(),
                  title: l.name,
                  sub: setlistSub(context, l),
                  lit: l.active,
                  onTap: () => picks.onSetlist(l),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One column: its [heading] over a scrolling list of [children], or the
/// [empty] line when there are none (nothing when [empty] is null).
class _Column extends StatelessWidget {
  const _Column({required this.heading, required this.children, this.empty});

  final Widget heading;
  final List<Widget> children;
  final String? empty;

  @override
  Widget build(BuildContext context) {
    final empty = this.empty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 8, 2),
          child: heading,
        ),
        Expanded(
          child: children.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: empty == null ? null : SearchEmpty(empty),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  children: children,
                ),
        ),
      ],
    );
  }
}
