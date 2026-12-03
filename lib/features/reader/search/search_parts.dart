import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// What a search popover layout does when something in it is picked.
typedef SearchPicks = ({
  ValueChanged<String> onRecent,
  ValueChanged<String> onRemoveRecent,
  VoidCallback onClearRecent,
  ValueChanged<Score> onScore,
  ValueChanged<Setlist> onSetlist,
});

/// A section's heading in capitals, with an optional text [action] at the
/// end ("Clear").
class SearchHeading extends StatelessWidget {
  const SearchHeading(this.text, {this.action, this.onAction, super.key});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.label(color: EncoreColors.white(0.5)),
            ),
          ),
          if (action != null)
            Tap(
              onTap: onAction,
              radius: 6,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  action,
                  style: EncoreText.sans(
                    size: 12,
                    weight: FontWeight.w500,
                    color: EncoreColors.amber,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Muted line shown where a section has nothing to list.
class SearchEmpty extends StatelessWidget {
  const SearchEmpty(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: EncoreText.sans(size: 13, color: EncoreColors.white(0.4)),
    ),
  );
}

/// A past search: tap to search it again, × to forget it.
class RecentSearchRow extends StatelessWidget {
  const RecentSearchRow({
    required this.query,
    required this.onTap,
    required this.onRemove,
    super.key,
  });

  final String query;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 10,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 10),
            AppIcon(
              TablerIcons.history,
              size: 14,
              color: EncoreColors.white(0.45),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                query,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 14,
                  color: EncoreColors.white(0.9),
                ),
              ),
            ),
            Tooltip(
              message: context.l10n.searchRemoveRecent,
              child: RoundIconButton(
                size: 36,
                iconSize: 12,
                icon: TablerIcons.x,
                background: Colors.transparent,
                foreground: EncoreColors.white(0.4),
                onTap: onRemove,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A score or setlist in a column: an optional [leading] picture, [title]
/// over [sub].
class SearchRow extends StatelessWidget {
  const SearchRow({
    required this.title,
    required this.sub,
    required this.onTap,
    this.leading,
    this.lit = false,
    super.key,
  });

  /// A score: its title over its composer, no page preview.
  factory SearchRow.score(Score s, {required VoidCallback onTap}) =>
      SearchRow(title: s.title, sub: s.composer, onTap: onTap);

  /// Picture before the texts; none for scores.
  final Widget? leading;
  final String title;
  final String sub;
  final VoidCallback onTap;

  /// Amber title: the setlist being played.
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            if (leading case final leading?) ...[
              leading,
              const SizedBox(width: 12),
            ],
            Expanded(child: _texts(title, sub, lit: lit)),
          ],
        ),
      ),
    );
  }
}

/// A setlist's leading tile: an amber playlist glyph.
class SetlistTile extends StatelessWidget {
  const SetlistTile({this.size = 30, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: EncoreColors.amber.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(8),
    ),
    alignment: Alignment.center,
    child: const AppIcon(
      TablerIcons.playlist,
      size: 15,
      color: EncoreColors.amber,
    ),
  );
}

/// Second line of a setlist: how many scores it holds.
String setlistSub(BuildContext context, Setlist l) =>
    context.l10n.commonScoreCount(l.scoreIds.length);

Widget _texts(String title, String sub, {bool lit = false}) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: 14,
        weight: FontWeight.w500,
        color: lit ? EncoreColors.amber : Colors.white,
      ),
    ),
    if (sub.isNotEmpty)
      Text(
        sub,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
      ),
  ],
);

/// A score or setlist as a card in a sideways-scrolling row (narrow
/// layout): an optional [leading] beside [title] over [sub].
class SearchCard extends StatelessWidget {
  const SearchCard({
    required this.title,
    required this.sub,
    required this.onTap,
    this.leading,
    this.lit = false,
    super.key,
  });

  /// Card width.
  static const width = 176.0;

  /// Picture before the texts; none for scores.
  final Widget? leading;
  final String title;
  final String sub;
  final VoidCallback onTap;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Tap(
        onTap: onTap,
        radius: 12,
        color: EncoreColors.white(0.04),
        border: Border.all(color: EncoreColors.white(0.08)),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Row(
            children: [
              if (leading case final leading?) ...[
                leading,
                const SizedBox(width: 10),
              ],
              Expanded(child: _texts(title, sub, lit: lit)),
            ],
          ),
        ),
      ),
    );
  }
}
