import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'library_search.dart';

/// The search popover's tabs: everything, or one kind.
enum SearchTab {
  all,
  scores,
  setlists,
  tools,
  settings;

  String label(AppLocalizations l10n) => switch (this) {
    all => l10n.commonAll,
    scores => l10n.toolbarScores,
    setlists => l10n.setlistsTitle,
    tools => l10n.toolsTitle,
    settings => l10n.settingsTitle,
  };

  /// How many of this kind [found] holds; null for All.
  int? count(LibrarySearch found) => switch (this) {
    all => null,
    scores => found.scores.length,
    setlists => found.setlists.length,
    tools => found.tools.length,
    settings => found.settings.length,
  };
}

/// The tabs under the search field, the [selected] one lit. While
/// [searching], each kind's tab says how many it found. Settings has no
/// tab where there are none to find (a score window). Scrolls sideways
/// when the popover is too narrow for all of them.
class SearchTabs extends StatelessWidget {
  const SearchTabs({
    required this.selected,
    required this.found,
    required this.searching,
    required this.onSelect,
    super.key,
  });

  final SearchTab selected;
  final LibrarySearch found;
  final bool searching;
  final ValueChanged<SearchTab> onSelect;

  /// The tabs offered: no Settings tab without settings to search.
  static List<SearchTab> offered() => [
    for (final t in SearchTab.values)
      if (t != SearchTab.settings || searchableSettings.isNotEmpty) t,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: [
          for (final t in offered())
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: _Tab(
                label: t.label(l10n),
                count: searching ? t.count(found) : null,
                selected: t == selected,
                onTap: () => onSelect(t),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    return Semantics(
      selected: selected,
      button: true,
      child: Tap(
        onTap: onTap,
        radius: 8,
        color: selected ? EncoreColors.white(0.1) : Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            child: Text.rich(
              TextSpan(
                text: label,
                children: [
                  if (count != null)
                    TextSpan(
                      text: ' $count',
                      style: EncoreText.sans(
                        size: 12,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                ],
              ),
              style: EncoreText.sans(
                size: 13,
                weight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? Colors.white : EncoreColors.white(0.7),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
