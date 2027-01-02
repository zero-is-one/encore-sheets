import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Saves a new setlist holding [scoreIds], named after the score when
/// there is one ("New setlist" in [l10n]'s language when there are more),
/// and returns it.
Setlist newSetlistWith(
  List<int> scoreIds,
  AppLocalizations l10n, {
  String? name,
}) => Library.shared.saveSetlist(
  Setlist(
    id: 'new',
    name:
        name ??
        (scoreIds.length == 1
            ? scoreById(scoreIds.first).title
            : l10n.setlistNew),
    meta: 'Setlist',
    scoreIds: scoreIds,
  ),
);

/// The dashed "+ New setlist with this" button.
class NewSetlistWithThisButton extends StatelessWidget {
  const NewSetlistWithThisButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: DashedBox(
        radius: 12,
        child: Tap(
          onTap: onTap,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  TablerIcons.plus,
                  size: 12,
                  color: EncoreColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    context.l10n.scoreMenuNewSetlistWithThis,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
