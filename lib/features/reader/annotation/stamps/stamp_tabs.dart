import '../../../../core/l10n/l10n.dart';
import 'stamps.dart';

/// Id of the stamps card's section that lists stamps used lately.
const recentTab = 'Recent';

/// Id of the section with the stamps the user starred.
const favouritesTab = 'Favourites';

/// Id of the section with the user's own stamps.
const mineTab = 'Mine';

/// A section's name in the app's language. [tab] is [favouritesTab],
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

/// A section for the stamps card to scroll to when it next shows (Mine,
/// after saving a stamp); it clears once used.
String? stampPaletteTab;

/// The card's sections: Favourites, Mine and Recent once they have
/// stamps, then the stamp categories.
List<String> stampTabsFor(StampPrefs prefs) => [
  if (prefs.favourites.isNotEmpty) favouritesTab,
  if (myStamps.isNotEmpty) mineTab,
  if (prefs.recent.isNotEmpty) recentTab,
  for (final c in stampCategories) c.name,
];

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

/// The stamp a category's button in the card's index shows.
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
