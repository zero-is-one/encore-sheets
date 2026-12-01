import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'stamps.dart';

/// Id of the palette tab that lists stamps used lately.
const recentTab = 'Recent';

/// Id of the palette tab with the stamps the user starred.
const favouritesTab = 'Favourites';

/// Id of the palette tab with the user's own stamps.
const mineTab = 'Mine';

/// A palette tab's name in the app's language. [tab] is [favouritesTab],
/// [recentTab], [mineTab] or a stamp category's name (English ids, kept
/// as they are).
String stampTabLabel(AppLocalizations l10n, String tab) => switch (tab) {
  favouritesTab => l10n.annotationStampTabFavourites,
  recentTab => l10n.annotationStampTabRecent,
  mineTab => l10n.annotationStampTabMine,
  'Dynamics' => l10n.annotationStampTabDynamics,
  'Accidentals' => l10n.annotationStampTabAccidentals,
  'Articulation' => l10n.annotationStampTabArticulation,
  'Ornaments' => l10n.annotationStampTabOrnaments,
  'Tempo' => l10n.annotationStampTabTempo,
  'Jazz' => l10n.annotationStampTabJazz,
  'Fingering' => l10n.annotationStampTabFingering,
  'Cues' => l10n.annotationStampTabCues,
  'Rehearsal' => l10n.annotationStampTabRehearsal,
  'Signs' => l10n.annotationStampTabSigns,
  _ => tab,
};

/// The palette tab to open: the one open last (kept while the app runs),
/// or Mine after saving a stamp.
String? stampPaletteTab;

/// The stamp panel's tabs as chips: wrapping onto more rows, or in one
/// row that scrolls sideways when [scroll].
class StampTabs extends StatelessWidget {
  const StampTabs({
    required this.tabs,
    required this.selected,
    required this.onSelect,
    this.scroll = false,
    super.key,
  });

  final bool scroll;

  final List<String> tabs;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final t in tabs)
        Tap(
          onTap: () => onSelect(t),
          radius: 15,
          color: t == selected ? EncoreColors.amber : EncoreColors.white(0.07),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Text(
              stampTabLabel(context.l10n, t),
              style: EncoreText.sans(
                size: 12.5,
                weight: FontWeight.w600,
                color: t == selected
                    ? EncoreColors.ink
                    : EncoreColors.white(0.75),
              ),
            ),
          ),
        ),
    ];
    if (!scroll) return Wrap(spacing: 4, runSpacing: 4, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: 4, children: chips),
    );
  }
}

/// The panel's tabs: Favourites and Recent once they have stamps, Mine,
/// then the stamp categories.
List<String> stampTabsFor(StampPrefs prefs) => [
  if (prefs.favourites.isNotEmpty) favouritesTab,
  if (prefs.recent.isNotEmpty) recentTab,
  mineTab,
  for (final c in stampCategories) c.name,
];

/// The tab to open first: the one open last, else Favourites, Recent or
/// the first category, whichever has stamps.
String firstStampTab(StampPrefs prefs) =>
    stampPaletteTab ??
    (prefs.favourites.isNotEmpty
        ? favouritesTab
        : prefs.recent.isNotEmpty
        ? recentTab
        : stampCategories.first.name);

/// The stamps [tab] lists, or those matching [query] when it isn't blank.
List<StampDef> stampsShown(String tab, String query, StampPrefs prefs) {
  if (query.trim().isNotEmpty) return searchStamps(query);
  return switch (tab) {
    favouritesTab => [for (final id in prefs.favourites) ?stampById(id)],
    recentTab => [for (final id in prefs.recent) ?stampById(id)],
    mineTab => myStamps,
    _ =>
      stampCategories.where((c) => c.name == tab).firstOrNull?.stamps ??
          const [],
  };
}

/// The stamp a category's button in the rail shows.
StampDef? stampTabIcon(String tab) => switch (tab) {
  'Dynamics' => const GlyphStamp('dynamicForte'),
  'Accidentals' => const GlyphStamp('accidentalFlat'),
  'Articulation' => const GlyphStamp('articAccentAbove'),
  'Ornaments' => const GlyphStamp('ornamentTrill'),
  'Tempo' => const GlyphStamp('metNoteQuarterUp'),
  'Jazz' => const GlyphStamp('brassDoitShort'),
  'Fingering' => const GlyphStamp('fingering1'),
  'Cues' => const IconStamp('eye', 'Eye'),
  'Rehearsal' => const FramedStamp('A', StampFrame.box),
  'Signs' => const GlyphStamp('segno'),
  _ => stampCategories.where((c) => c.name == tab).firstOrNull?.stamps.first,
};
