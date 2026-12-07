import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/window_mode.dart';

/// A score row's ⋯ menu in the Scores popover: favorite or unfavorite the
/// score, add it to a setlist (which opens the setlist picker in its
/// place), preview its pages, or edit its metadata (which opens the
/// Metadata popup).
class ScoreRowMenu extends StatelessWidget {
  const ScoreRowMenu({
    required this.score,
    required this.favorite,
    required this.onFavorite,
    required this.onAddTo,
    required this.onEditMetadata,
    this.onPreview,
    this.onNewTab,
    this.onSelect,
    super.key,
  });

  static const width = 240.0;

  /// Rough height, for placing it above its button near the bottom.
  static const height = 316.0;

  final Score score;
  final bool favorite;
  final VoidCallback onFavorite;
  final VoidCallback onAddTo;
  final VoidCallback onEditMetadata;

  /// A look through the score's pages (no item without it).
  final VoidCallback? onPreview;

  /// Opens the score in a new reader tab (no item without it).
  final VoidCallback? onNewTab;

  /// Starts select mode with this score selected (from a long press).
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
            child: Text(
              score.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
            ),
          ),
          // A score window only reads the library: Preview and New tab.
          if (!WindowMode.scoreWindow) ...[
            _Item(
              icon: favorite ? TablerIcons.heart_off : TablerIcons.heart,
              color: EncoreColors.rose,
              label: favorite
                  ? l10n.browseRemoveFromFavorites
                  : l10n.browseAddToFavorites,
              onTap: onFavorite,
            ),
            _Item(
              icon: TablerIcons.playlist_add,
              label: l10n.setlistAddTo,
              onTap: onAddTo,
            ),
          ],
          if (onPreview case final preview?)
            _Item(
              icon: TablerIcons.eye,
              label: l10n.browsePreview,
              onTap: preview,
            ),
          if (!WindowMode.scoreWindow)
            _Item(
              icon: TablerIcons.pencil,
              label: l10n.browseEditMetadata,
              onTap: onEditMetadata,
            ),
          if (onNewTab case final open?)
            _Item(
              icon: TablerIcons.browser_plus,
              label: l10n.tabsNew,
              onTap: open,
            ),
          if (onSelect case final select? when !WindowMode.scoreWindow)
            _Item(
              icon: TablerIcons.checkbox,
              label: l10n.browseSelect,
              onTap: select,
            ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            spacing: 12,
            children: [
              AppIcon(icon, size: 15, color: color ?? EncoreColors.white(0.8)),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
