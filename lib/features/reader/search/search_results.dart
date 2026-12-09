import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import 'library_search.dart';
import 'search_parts.dart';
import 'search_tabs.dart';

/// One heading's worth of a search list: its [kind] ([SearchTab.all] for
/// Best match), its rows, whether it holds [more] than it shows, and
/// whether they're the [recent] ones (headed "Recent …").
typedef SearchSection = ({
  SearchTab kind,
  List<SearchItem> items,
  bool more,
  bool recent,
});

/// Rows a kind shows under All while searching; its tab shows them all.
const searchSectionLimit = 5;

/// The sections the popover lists, in order. While [searching], All
/// shows the best match, then up to [searchSectionLimit] of each kind
/// (the best match isn't repeated); a kind's tab shows every match. With
/// no search, All shows recent scores and the setlists played or opened
/// lately, or every setlist before any has been (tools and settings are
/// the pills above); a kind's tab lists that kind.
List<SearchSection> searchSections(
  LibrarySearch found,
  SearchTab tab, {
  required bool searching,
}) {
  List<SearchItem> of(SearchTab kind) => switch (kind) {
    SearchTab.scores => [for (final s in found.scores) scoreItem(s)],
    SearchTab.setlists => [for (final l in found.setlists) setlistItem(l)],
    SearchTab.tools => [for (final t in found.tools) toolItem(t)],
    SearchTab.settings => [for (final e in found.settings) settingItem(e)],
    SearchTab.all => const [],
  };
  if (tab != SearchTab.all) {
    return [(kind: tab, items: of(tab), more: false, recent: false)];
  }
  if (!searching) {
    final setlists = of(SearchTab.setlists);
    final recent = found.recentSetlists;
    return [
      (
        kind: SearchTab.scores,
        items: of(SearchTab.scores),
        more: false,
        recent: true,
      ),
      (
        kind: SearchTab.setlists,
        items: recent == 0 ? setlists : setlists.take(recent).toList(),
        more: recent > 0 && setlists.length > recent,
        recent: recent > 0,
      ),
    ];
  }
  final best = found.best;
  return [
    if (best != null)
      (kind: SearchTab.all, items: [best], more: false, recent: false),
    for (final kind in SearchTabs.offered().skip(1))
      if (of(kind).where((i) => i != best).toList() case final items
          when items.isNotEmpty)
        (
          kind: kind,
          items: items.take(searchSectionLimit).toList(),
          more: items.length > searchSectionLimit,
          recent: false,
        ),
  ];
}

/// Every row of [sections], in order: what the arrow keys step through.
List<SearchItem> sectionItems(List<SearchSection> sections) => [
  for (final s in sections) ...s.items,
];

/// The popover's list under the tabs: [sections] under their headings,
/// the [selected] row tinted. The recents view (All, nothing typed) puts
/// scores and setlists side by side when [wide], one above the other
/// when not.
class SearchResults extends StatelessWidget {
  const SearchResults({
    required this.sections,
    required this.searching,
    required this.tab,
    required this.wide,
    required this.picks,
    this.selected,
    super.key,
  });

  final List<SearchSection> sections;
  final bool searching;
  final SearchTab tab;
  final bool wide;
  final SearchPicks picks;
  final SearchItem? selected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!searching && tab == SearchTab.all && wide && sections.length == 2) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _list(context, [sections[0]])),
          Container(
            width: 1,
            margin: const EdgeInsets.symmetric(vertical: 12),
            color: EncoreColors.white(0.07),
          ),
          Expanded(child: _list(context, [sections[1]])),
        ],
      );
    }
    if (sections.every((s) => s.items.isEmpty)) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: SearchEmpty(l10n.searchNoMatches),
        ),
      );
    }
    return _list(context, sections);
  }

  Widget _list(BuildContext context, List<SearchSection> sections) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
      children: [
        for (final s in sections) ...[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 2, 0),
            child: SearchHeading(
              _heading(context, s),
              action: s.more ? context.l10n.commonAll : null,
              onAction: () => picks.onTab(s.kind),
            ),
          ),
          if (s.items.isEmpty) SearchEmpty(context.l10n.searchNoMatches),
          for (final item in s.items)
            SearchItemRow(
              item: item,
              selected: item == selected,
              onTap: () => picks.onItem(item),
            ),
        ],
      ],
    );
  }

  String _heading(BuildContext context, SearchSection s) {
    final l10n = context.l10n;
    return switch (s.kind) {
      SearchTab.all => l10n.searchBestMatch,
      SearchTab.scores when s.recent => l10n.searchRecentScores,
      SearchTab.setlists when s.recent => l10n.searchRecentSetlists,
      final kind => kind.label(l10n),
    };
  }
}
