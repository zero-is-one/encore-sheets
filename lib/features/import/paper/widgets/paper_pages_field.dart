import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// How many pages: minus and plus, and the usual numbers to tap.
class PaperPagesField extends StatelessWidget {
  const PaperPagesField({
    required this.pages,
    required this.onChanged,
    super.key,
  });

  final int pages;
  final ValueChanged<int> onChanged;

  static const most = 99;
  static const _usual = [1, 2, 4, 6, 8];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          height: 44,
          decoration: BoxDecoration(
            color: EncoreColors.fillRaised,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _step(TablerIcons.minus, l10n.blankPaperFewer, pages - 1),
              SizedBox(
                width: 30,
                child: Text(
                  '$pages',
                  key: const ValueKey('paper-pages'),
                  semanticsLabel: l10n.commonPageCount(pages),
                  textAlign: TextAlign.center,
                  style: EncoreText.sans(
                    size: TextSize.subhead,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              _step(TablerIcons.plus, l10n.blankPaperMore, pages + 1),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (final n in _usual) _chip(l10n, n)],
        ),
      ],
    );
  }

  Widget _step(IconData icon, String tooltip, int to) {
    final onTap = to < 1 || to > most ? null : () => onChanged(to);
    return SizedBox.square(
      dimension: 44,
      child: Tap(
        onTap: onTap,
        tooltip: tooltip,
        radius: 12,
        child: Center(
          child: AppIcon(
            icon,
            size: 16,
            color: onTap == null ? EncoreColors.disabledText : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _chip(AppLocalizations l10n, int n) {
    final on = n == pages;
    return SizedBox(
      width: 31,
      height: 44,
      child: Tap(
        onTap: () => onChanged(n),
        selected: on,
        semanticLabel: l10n.commonPageCount(n),
        // Side by side: each takes only its own taps.
        minHit: 0,
        radius: 10,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: Center(
          child: Text(
            '$n',
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w600,
              color: on ? EncoreColors.amber : EncoreColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
