import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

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

/// The stamp palette's tabs: chips that wrap onto a second row, so every
/// tab stays in view.
class StampTabs extends StatelessWidget {
  const StampTabs({
    required this.tabs,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<String> tabs;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [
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
    ],
  );
}
