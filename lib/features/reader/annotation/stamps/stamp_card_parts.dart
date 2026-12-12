import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'stamp_maker.dart';
import 'stamp_paint.dart';
import 'stamp_tabs.dart';
import 'stamps.dart';

/// The stamps card's index: a thin column with a button per section
/// (Favourites, Recent and Mine as icons, each category as one of its
/// stamps). Tapping one scrolls the list to it; [selected] is lit.
class StampIndex extends StatelessWidget {
  const StampIndex({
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
    return SingleChildScrollView(
      child: Column(
        spacing: 2,
        children: [
          for (final t in tabs)
            _IndexButton(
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
    );
  }
}

class _IndexButton extends StatelessWidget {
  const _IndexButton({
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
    final fg = selected ? EncoreColors.amber : EncoreColors.textTertiary;
    final s = stamp;
    return Tooltip(
      message: label,
      waitDuration: const Duration(milliseconds: 400),
      child: Tap(
        onTap: onTap,
        radius: 8,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: SizedBox(
          width: 32,
          height: 34,
          child: Center(
            child: icon != null || s == null
                ? AppIcon(icon ?? TablerIcons.music, size: 15, color: fg)
                : StampPreview(stamp: s, color: fg, box: 16),
          ),
        ),
      ),
    );
  }
}

/// A section's heading in the stamps card's list.
class StampSectionLabel extends StatelessWidget {
  const StampSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 6),
    child: Text(
      text.toUpperCase(),
      style: EncoreText.sans(
        size: TextSize.caption,
        weight: FontWeight.w600,
        color: EncoreColors.textTertiary,
      ).copyWith(letterSpacing: 0.6),
    ),
  );
}

/// The amber + beside the search field that opens the stamp maker.
class NewStampButton extends StatelessWidget {
  const NewStampButton({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.l10n.annotationStampNew,
    child: const Tap(
      onTap: openStampMaker,
      radius: 10,
      color: EncoreColors.amber,
      child: SizedBox.square(
        dimension: 36,
        child: Center(
          child: AppIcon(TablerIcons.plus, size: 18, color: EncoreColors.ink),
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
      color: EncoreColors.fill,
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
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
