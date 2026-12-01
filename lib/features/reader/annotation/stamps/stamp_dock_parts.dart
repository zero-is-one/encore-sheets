import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../toolbar_parts.dart';
import 'stamp_maker.dart';
import 'stamp_maker_parts.dart';
import 'stamp_paint.dart';
import 'stamp_tabs.dart';
import 'stamps.dart';

/// The top of the stamps panel: the chosen stamp on paper, in the colour
/// it will be placed in, its name, a star to favourite it, and a button
/// that folds the panel down to a strip ([foldIcon] points the way).
class StampHeader extends StatelessWidget {
  const StampHeader({
    required this.stamp,
    required this.color,
    required this.foldIcon,
    this.large = true,
    super.key,
  });

  final String stamp;
  final Color color;
  final IconData foldIcon;

  /// A tall preview above the name; else a small one beside it.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final prefs = StampPrefs.shared;
    final def = stampById(stamp);
    final starred = prefs.isFavourite(stamp);
    final preview = StampPaper(
      height: large ? 96 : 52,
      child: Center(
        child: def == null
            ? const SizedBox.shrink()
            : StampPreview(stamp: def, color: color, box: large ? 56 : 32),
      ),
    );
    final row = Row(
      children: [
        Expanded(
          child: Text(
            def == null ? '' : stampLabel(def),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: 14, weight: FontWeight.w600),
          ),
        ),
        if (def != null)
          ToolbarButton(
            icon: starred ? TablerIcons.star_filled : TablerIcons.star,
            color: starred ? EncoreColors.amber : null,
            tooltip: starred
                ? context.l10n.browseRemoveFromFavorites
                : context.l10n.browseAddToFavorites,
            onTap: () => prefs.toggleFavourite(stamp),
          ),
        ToolbarButton(
          icon: foldIcon,
          tooltip: context.l10n.annotationStampShowLess,
          onTap: () => prefs.setCompact(true),
        ),
      ],
    );
    if (large) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [preview, const SizedBox(height: 6), row],
      );
    }
    return Row(
      children: [
        SizedBox(width: 84, child: preview),
        const SizedBox(width: 10),
        Expanded(child: row),
      ],
    );
  }
}

/// The side panel's column of tabs: Favourites, Recent and Mine as
/// icons, each category as one of its stamps, and New stamp at the end.
class StampRail extends StatelessWidget {
  const StampRail({
    required this.tabs,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<String> tabs;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              spacing: 2,
              children: [
                for (final t in tabs)
                  _RailButton(
                    label: stampTabLabel(l10n, t),
                    selected: t == selected,
                    onTap: () => onSelect(t),
                    icon: switch (t) {
                      favouritesTab => TablerIcons.star,
                      recentTab => TablerIcons.clock,
                      mineTab => TablerIcons.user,
                      _ => null,
                    },
                    stamp: stampTabIcon(t),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        _RailButton(
          label: l10n.annotationStampNew,
          icon: TablerIcons.plus,
          selected: false,
          onTap: openStampMaker,
        ),
      ],
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.stamp,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final StampDef? stamp;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? EncoreColors.ink : EncoreColors.white(0.8);
    final s = stamp;
    return Tooltip(
      message: label,
      waitDuration: const Duration(milliseconds: 400),
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: selected ? EncoreColors.amber : Colors.transparent,
        child: SizedBox.square(
          dimension: 40,
          child: Center(
            child: icon != null || s == null
                ? AppIcon(icon ?? TablerIcons.music, size: 18, color: fg)
                : StampPreview(stamp: s, color: fg, box: 20),
          ),
        ),
      ),
    );
  }
}

/// A dashed tile that opens the stamp maker, at the end of Mine.
class NewStampTile extends StatelessWidget {
  const NewStampTile({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.l10n.annotationStampNew,
    child: Tap(
      onTap: openStampMaker,
      radius: 10,
      border: Border.all(color: EncoreColors.white(0.3)),
      child: SizedBox(
        width: 56,
        height: 46,
        child: Center(
          child: AppIcon(
            TablerIcons.plus,
            size: 18,
            color: EncoreColors.white(0.75),
          ),
        ),
      ),
    ),
  );
}

/// Under a search: makes a text stamp of the words searched for.
class MakeFromSearch extends StatelessWidget {
  const MakeFromSearch({required this.query, required this.onTap, super.key});

  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Tap(
      onTap: onTap,
      radius: 10,
      color: EncoreColors.white(0.06),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          spacing: 8,
          children: [
            const AppIcon(
              TablerIcons.text_plus,
              size: 16,
              color: EncoreColors.amber,
            ),
            Expanded(
              child: Text(
                context.l10n.annotationStampMakeFrom(query.trim()),
                style: EncoreText.sans(size: 13, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
