import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';
import 'score_menus.dart';
import 'score_summary.dart';
import 'setlist_running_order.dart';

/// The reader's title dropdown, in or out of a setlist: the score on top
/// ([ScoreSummary], with the info button), then below it the setlist's
/// running order when reading one, or else "Add to setlist…" and the
/// setlists the score is in (tapping one reads the score from it).
class ScoreDropdown extends StatefulWidget {
  const ScoreDropdown({
    required this.score,
    required this.setlist,
    required this.setlistSlot,
    required this.onPickPiece,
    required this.onInfo,
    required this.onDismiss,
    super.key,
  });

  final Score score;
  final Setlist? setlist;
  final int setlistSlot;
  final ValueChanged<int> onPickPiece;
  final VoidCallback onInfo;
  final VoidCallback onDismiss;

  @override
  State<ScoreDropdown> createState() => _ScoreDropdownState();
}

class _ScoreDropdownState extends State<ScoreDropdown> {
  /// Showing the "add to setlist" checklist instead.
  bool _adding = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.score;
    if (_adding) {
      return AddToSetlistMenu(scoreIds: [s.id], onDone: widget.onDismiss);
    }
    final l = widget.setlist;
    return FrostedPanel(
      width: 340,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScoreSummary(score: s, onInfo: widget.onInfo),
          const SizedBox(height: 12),
          Divider(height: 1, color: EncoreColors.white(0.08)),
          const SizedBox(height: 8),
          if (l != null)
            SetlistRunningOrder(
              setlist: l,
              slot: widget.setlistSlot,
              onPick: widget.onPickPiece,
            )
          else
            ..._setlistLinks(s),
        ],
      ),
    );
  }

  /// Outside a setlist: "Add to setlist…" and the setlists the score is in.
  List<Widget> _setlistLinks(Score s) {
    final l10n = context.l10n;
    final setlists = [
      for (final l in Library.shared.visibleSetlists)
        if (l.scoreIds.contains(s.id)) l,
    ];
    return [
      _row(
        TablerIcons.plus,
        l10n.scoreMenuAddToSetlist,
        null,
        () => setState(() => _adding = true),
      ),
      if (setlists.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
          child: Text(
            l10n.scoreMenuInSetlists(setlists.length),
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
        ),
        for (final l in setlists)
          _row(
            TablerIcons.playlist,
            l.name,
            l10n.scoreMenuPosition(setlistIndex(l, s) + 1, l.scoreIds.length),
            () => replaceReader(context, s, setlist: l, continuing: true),
          ),
      ],
    ];
  }

  Widget _row(
    IconData icon,
    String label,
    String? trailing,
    VoidCallback onTap,
  ) => SizedBox(
    height: 40,
    child: Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              child: AppIcon(icon, size: 12, color: EncoreColors.white(0.7)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: 13.5),
              ),
            ),
            if (trailing != null)
              Text(
                trailing,
                style: EncoreText.sans(
                  size: 11,
                  color: EncoreColors.white(0.4),
                ),
              ),
            const SizedBox(width: 8),
            AppIcon(
              TablerIcons.chevron_right,
              size: 10,
              color: EncoreColors.white(0.3),
              directional: true,
            ),
          ],
        ),
      ),
    ),
  );
}
