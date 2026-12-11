import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import 'library_search.dart';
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
/// the [pages] whose text matched after the scores.
/// With no search: recent scores and the setlists played or opened
/// lately, or every setlist before any has been (tools and settings are
/// the pills above).
List<SearchSection> searchSections(
  LibrarySearch found, {
  required bool searching,
  List<SearchItem> pages = const [],
}) {
  List<SearchItem> of(SearchKind kind) => switch (kind) {
    SearchKind.scores => [for (final s in found.scores) scoreItem(s)],
    SearchKind.setlists => [for (final l in found.setlists) setlistItem(l)],
    SearchKind.tools => [for (final t in found.tools) toolItem(t)],
    SearchKind.settings => [for (final e in found.settings) settingItem(e)],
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
    super.key,
  });

  final List<SearchSection> sections;
  final bool searching;
  final bool wide;

  /// A score, setlist, tool or setting row was picked.
  final ValueChanged<SearchItem> onItem;
  final SearchItem? selected;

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
            child: SearchHeading(_heading(context, s)),
          ),
          if (s.items.isEmpty) SearchEmpty(context.l10n.searchNoMatches),
          for (final item in s.items)
            SearchItemRow(
              item: item,
              selected: item == selected,
              onTap: () => onItem(item),
            ),
        ],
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
