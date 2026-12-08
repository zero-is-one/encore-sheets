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
/// ([ScoreSummary], with the edit button), then below it the setlist's
/// running order when reading one, or else the setlists the score is in
/// (tapping one reads the score from it) and "Add to setlist…".
class ScoreDropdown extends StatefulWidget {
  const ScoreDropdown({
    required this.score,
    required this.setlist,
    required this.setlistSlot,
    required this.onPickPiece,
    required this.onEdit,
    required this.onNewTab,
    required this.onDismiss,
    super.key,
  });

  final Score score;
  final Setlist? setlist;
  final int setlistSlot;
  final ValueChanged<int> onPickPiece;
  final VoidCallback onEdit;

  /// Opens this score, on this page, in a new tab.
  final VoidCallback onNewTab;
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
      width: 360,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScoreSummary(score: s, onEdit: widget.onEdit, compact: l != null),
          const SizedBox(height: 14),
          if (l != null)
            SetlistRunningOrder(
              setlist: l,
              slot: widget.setlistSlot,
              onPick: widget.onPickPiece,
            )
          else
            ..._setlistLinks(s),
          const SizedBox(height: 6),
          _NewTabRow(onTap: widget.onNewTab),
        ],
      ),
    );
  }

  /// Outside a setlist: the setlists the score is in, then "Add to
  /// setlist…".
  List<Widget> _setlistLinks(Score s) {
    final l10n = context.l10n;
    final setlists = [
      for (final l in Library.shared.visibleSetlists)
        if (l.scoreIds.contains(s.id)) l,
    ];
    return [
      if (setlists.isNotEmpty) ...[
        Divider(height: 1, color: EncoreColors.white(0.08)),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
          child: Text(
            l10n.scoreMenuInSetlists(setlists.length),
            style: EncoreText.label(color: EncoreColors.white(0.55)),
          ),
        ),
        for (final l in setlists)
          _SetlistLink(
            name: l.name,
            position: l10n.scoreMenuPosition(
              setlistIndex(l, s) + 1,
              l.scoreIds.length,
            ),
            onTap: () =>
                replaceReader(context, s, setlist: l, continuing: true),
          ),
        const SizedBox(height: 10),
      ],
      SizedBox(
        height: 44,
        child: DashedBox(
          radius: 12,
          color: EncoreColors.white(0.22),
          child: Tap(
            onTap: () => setState(() => _adding = true),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                const AppIcon(TablerIcons.plus, size: 13),
                Flexible(
                  child: Text(
                    l10n.scoreMenuAddToSetlist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }
}

/// A setlist the score is in: its name and the score's place in it; tapping
/// reads the score from that setlist.
class _SetlistLink extends StatelessWidget {
  const _SetlistLink({
    required this.name,
    required this.position,
    required this.onTap,
  });

  final String name;
  final String position;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            const AppIcon(
              TablerIcons.playlist,
              size: 14,
              color: EncoreColors.amber,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: 13.5),
              ),
            ),
            Text(
              position,
              style: EncoreText.sans(size: 11, color: EncoreColors.white(0.55)),
            ),
            const SizedBox(width: 8),
            AppIcon(
              TablerIcons.chevron_right,
              size: 10,
              color: EncoreColors.white(0.4),
              directional: true,
            ),
          ],
        ),
      ),
    ),
  );
}

/// "New tab": the open score, on this page, in a tab of its own.
class _NewTabRow extends StatelessWidget {
  const _NewTabRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          spacing: 12,
          children: [
            AppIcon(
              TablerIcons.browser_plus,
              size: 14,
              color: EncoreColors.white(0.8),
            ),
            Expanded(
              child: Text(
                context.l10n.tabsNew,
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
