import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/storage/db/search_db.dart';
import '../../../core/theme/encore_colors.dart';
import '../browse/score_filter.dart' show searchFieldsKey;
import '../settings/setting_entries.dart';
import 'library_search.dart';
import 'note_search.dart';
import 'recent_searches.dart';
import 'search_kind.dart';
import 'search_parts.dart';

/// One heading's worth of a search list: its [kind], its rows, and
/// whether they're the [recent] ones (headed "Recent …").
typedef SearchSection = ({
  SearchKind kind,
  List<SearchItem> items,
  bool recent,
});

/// The sections the popover lists, in order. While [searching]: the best
/// match, then every match of each kind (the best match isn't repeated),
/// the [notes] and [pages] whose text matched after the scores.
/// With no search: recent scores and the setlists played or opened
/// lately, or every setlist before any has been (tools and settings are
/// the pills above).
List<SearchSection> searchSections(
  LibrarySearch found, {
  required bool searching,
  List<SearchItem> notes = const [],
  List<SearchItem> pages = const [],
}) {
  List<SearchItem> of(SearchKind kind) => switch (kind) {
    SearchKind.scores => [for (final s in found.scores) scoreItem(s)],
    SearchKind.setlists => [for (final l in found.setlists) setlistItem(l)],
    SearchKind.tools => [for (final t in found.tools) toolItem(t)],
    SearchKind.settings => [for (final e in found.settings) settingItem(e)],
    SearchKind.notes => notes,
    SearchKind.pages => pages,
    SearchKind.best => const [],
  };
  if (!searching) {
    final setlists = of(SearchKind.setlists);
    final recent = found.recentSetlists;
    return [
      (kind: SearchKind.scores, items: of(SearchKind.scores), recent: true),
      (
        kind: SearchKind.setlists,
        items: recent == 0 ? setlists : setlists.take(recent).toList(),
        recent: recent > 0,
      ),
    ];
  }
  final best = found.best;
  return [
    if (best != null) (kind: SearchKind.best, items: [best], recent: false),
    for (final kind in SearchKind.values.skip(1))
      if (of(kind).where((i) => i != best).toList() case final items
          when items.isNotEmpty)
        (kind: kind, items: items, recent: false),
  ];
}

/// Every row of [sections], in order: what the arrow keys step through.
List<SearchItem> sectionItems(List<SearchSection> sections) => [
  for (final s in sections) ...s.items,
];

/// A search's results ([searchLibrary], [searchSections], [sectionItems])
/// as last worked out, kept until what they come from changes: the query,
/// the library, past searches, the found pages and notes, the search fields or the
/// language. An arrow key or a drag of the popover's edge leaves them be.
class KeptSearchResults {
  Object? _key;
  List<PageHit>? _pages;
  List<WrittenNote>? _notes;
  ({LibrarySearch found, List<SearchSection> sections, List<SearchItem> items})?
  _kept;

  /// The results for [query]. [recentTick] moves on as [recent] changes.
  ({LibrarySearch found, List<SearchSection> sections, List<SearchItem> items})
  of(
    String query, {
    required AppLocalizations l10n,
    required RecentSearches recent,
    required int recentTick,
    required List<PageHit> pages,
    List<WrittenNote> notes = const [],
  }) {
    final library = Library.shared;
    final key = (
      library,
      library.revision,
      recent,
      recentTick,
      query,
      l10n,
      searchFieldsKey(),
    );
    // Pages and notes arrive later. Keep the ranked library matches and only
    // rebuild the sections, resolving hits against the current library.
    final kept = key == _key ? _kept : null;
    if (kept != null && identical(_pages, pages) && identical(_notes, notes)) {
      return kept;
    }
    final found =
        kept?.found ??
        searchLibrary(
          query,
          recent: recent.queries,
          l10n: l10n,
          openedSetlists: recent.setlistIds,
        );
    final sections = searchSections(
      found,
      searching: query.trim().isNotEmpty,
      notes: [
        for (final n in notes)
          if (library.liveScore(n.scoreId) case final s?
              when library.inCurrent(s))
            pageItem(s, (
              page: n.page,
              snippet: markMatch(n.text, query),
              note: n.kind,
            )),
      ],
      pages: [
        for (final h in pages)
          if (library.liveScore(h.scoreId) case final s?
              when library.inCurrent(s))
            pageItem(s, (page: h.page, snippet: h.snippet, note: null)),
      ],
    );
    _key = key;
    _pages = pages;
    _notes = notes;
    return _kept = (
      found: found,
      sections: sections,
      items: sectionItems(sections),
    );
  }
}

/// The popover's list under the field: [sections] under their headings,
/// the [selected] row tinted. The recents view (nothing typed) puts
/// scores and setlists side by side when [wide], one above the other
/// when not.
class SearchResults extends StatelessWidget {
  const SearchResults({
    required this.sections,
    required this.searching,
    required this.wide,
    required this.onItem,
    this.selected,
    this.choiceRows = const {},
    super.key,
  });

  final List<SearchSection> sections;
  final bool searching;
  final bool wide;

  /// A score, setlist, tool or setting row was picked.
  final ValueChanged<SearchItem> onItem;
  final SearchItem? selected;

  /// A key for the row of each setting that opens a menu, so the menu can
  /// open at it.
  final Map<SettingEntry, GlobalKey> choiceRows;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!searching && wide && sections.length == 2) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _list(context, [sections[0]])),
          Container(
            width: 1,
            margin: const EdgeInsets.symmetric(vertical: 12),
            color: EncoreColors.fillRaised,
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

  /// Each section's heading, then its rows, built only as they scroll
  /// into view: a short search can match most of a big library.
  Widget _list(BuildContext context, List<SearchSection> sections) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
          sliver: SliverMainAxisGroup(
            slivers: [
              for (final s in sections) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 2, 0),
                    child: SearchHeading(_heading(context, s)),
                  ),
                ),
                if (s.items.isEmpty)
                  SliverToBoxAdapter(
                    child: SearchEmpty(context.l10n.searchNoMatches),
                  ),
                SliverList.builder(
                  itemCount: s.items.length,
                  itemBuilder: (context, j) {
                    final item = s.items[j];
                    return SearchItemRow(
                      key: choiceRows[item.setting],
                      item: item,
                      selected: item == selected,
                      onTap: () => onItem(item),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _heading(BuildContext context, SearchSection s) {
    final l10n = context.l10n;
    return switch (s.kind) {
      SearchKind.scores when s.recent => l10n.searchRecentScores,
      SearchKind.setlists when s.recent => l10n.searchRecentSetlists,
      final kind => kind.label(l10n),
    };
  }
}
