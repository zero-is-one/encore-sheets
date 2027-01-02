import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A setlist in Add to setlist: its name over how many scores it has, or
/// where the scores being added ([scoreIds]) are in it, and a button that
/// says Add, or Added once they all are. As tall as a folder's row.
class AddToSetlistRow extends StatelessWidget {
  const AddToSetlistRow({
    required this.setlist,
    required this.scoreIds,
    required this.onToggle,
    this.folder = '',
    this.inTree = false,
    super.key,
  });

  final Setlist setlist;
  final List<int> scoreIds;

  /// Adds the scores that aren't in it, or takes them out if they all are.
  final VoidCallback onToggle;

  /// The path of the folder it's in, where the list doesn't show folders.
  final String folder;

  /// Lines up with the folders around it.
  final bool inTree;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final held = scoreIds.where(setlist.scoreIds.contains).length;
    final added = held == scoreIds.length;
    return MergeSemantics(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(inTree ? 26 : 6, 10, 0, 10),
        child: Row(
          children: [
            const AppIcon(
              TablerIcons.playlist,
              size: 16,
              color: EncoreColors.setlist,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    setlist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    _detail(l10n, held),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: held > 0
                          ? EncoreColors.setlist
                          : EncoreColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _AddButton(
              label: added
                  ? l10n.setlistAddAdded
                  : held > 0
                  ? l10n.setlistAddRest(scoreIds.length - held)
                  : l10n.commonAdd,
              added: added,
              onTap: onToggle,
            ),
          ],
        ),
      ),
    );
  }

  String _detail(AppLocalizations l10n, int held) {
    final String detail;
    if (held == 0) {
      detail = l10n.setlistRowScoreCount(setlist.count);
    } else if (scoreIds.length == 1) {
      final at = setlist.placeOf(setlist.scoreIds.indexOf(scoreIds.first));
      detail = l10n.scoreMenuPosition(at.number, at.of);
    } else if (held == scoreIds.length) {
      detail = l10n.setlistAddHoldsAll(held);
    } else {
      detail = l10n.setlistAddHoldsSome(held, scoreIds.length);
    }
    return [detail, if (folder.isNotEmpty) folder].join(' · ');
  }
}

/// "+ Add", or "✓ Added".
class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.label,
    required this.added,
    required this.onTap,
  });

  final String label;
  final bool added;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 10,
    tooltip: added ? context.l10n.setlistTakeOut : context.l10n.setlistAddTo,
    color: added
        ? Colors.transparent
        : EncoreColors.amber.withValues(alpha: 0.14),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 84, minHeight: 36),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(
              added ? TablerIcons.check : TablerIcons.plus,
              size: 14,
              color: added ? EncoreColors.emerald : EncoreColors.amber,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              maxLines: 1,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w600,
                color: added ? EncoreColors.textSecondary : EncoreColors.amber,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A row of Add to setlist that leads somewhere: a new setlist (in amber),
/// every setlist ([count] of them, with an arrow), or the rest of a part.
class AddToSetlistLink extends StatelessWidget {
  const AddToSetlistLink({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.count,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final int? count;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 10,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            AppIcon(icon, size: 16, color: color ?? EncoreColors.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w500,
                  color: color ?? EncoreColors.textPrimary,
                ),
              ),
            ),
            if (count case final count?) ...[
              const SizedBox(width: 12),
              Text(
                '$count',
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textMuted,
                ),
              ),
              const SizedBox(width: 10),
              AppIcon(
                TablerIcons.chevron_right,
                size: 12,
                color: EncoreColors.textTertiary,
                directional: true,
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
      ),
    ),
  );
}
