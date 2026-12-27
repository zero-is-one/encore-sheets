import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../ensemble/shared/shared_scores.dart';
import '../browse/add_to_setlist_menu.dart';
import '../browse/list_popover_panel.dart';
import '../open_reader.dart';
import 'score_summary.dart';

/// The reader's title dropdown for the open score: the score on top
/// ([ScoreSummary], with the edit button), then the setlists the score is
/// in (tapping one reads the score from it) and "Add to setlist…".
///
/// For a score read on its own: in a setlist, the title opens the setlist
/// instead (see SetlistDropdown). It scrolls when it's taller than the room
/// under [top].
class ScoreDropdown extends StatefulWidget {
  const ScoreDropdown({
    required this.score,
    required this.onEdit,
    required this.onDismiss,
    this.onEditSetlist,
    this.top = 0,
    super.key,
  });

  static const _pad = ListPopoverPanel.pad;

  final Score score;

  final VoidCallback onEdit;
  final VoidCallback onDismiss;

  /// Opens a setlist in the setlist editor (one made with New setlist
  /// with this).
  final ValueChanged<Setlist>? onEditSetlist;

  /// Distance from the top of the screen to the dropdown.
  final double top;

  @override
  State<ScoreDropdown> createState() => _ScoreDropdownState();
}

class _ScoreDropdownState extends State<ScoreDropdown> with ReopenAware {
  /// Showing the Add to setlist picker instead.
  bool _adding = false;

  /// Opens on the score again, however it was left.
  @override
  void reopened() => _adding = false;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: ListPopoverPanel.sizeOf(context, widget.top).height,
    ),
    child: _panel(context),
  );

  Widget _panel(BuildContext context) {
    final s = widget.score;
    if (_adding) {
      final size = ListPopoverPanel.sizeOf(context, widget.top);
      return SizedBox(
        width: size.width,
        child: AddToSetlistMenu(
          scoreIds: [s.id],
          size: size,
          onDone: widget.onDismiss,
          onBack: () => setState(() => _adding = false),
          onCreated: widget.onEditSetlist,
        ),
      );
    }
    return FrostedPanel(
      width: ListPopoverPanel.sizeOf(context, 0).width,
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ScoreDropdown._pad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScoreSummary(
              score: s,
              onEdit: SharedScores.has(s) ? null : widget.onEdit,
            ),
            const SizedBox(height: 14),
            // One shared for an Ensemble session isn't the library's.
            if (SharedScores.has(s))
              Text(
                context.l10n.ensembleSharedOnly(
                  SharedScores.shared.leaderOf(s.id) ?? '',
                ),
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textTertiary,
                ),
              )
            else
              ..._setlistLinks(s),
          ],
        ),
      ),
    );
  }

  /// The setlists the score is in, then "Add to setlist…".
  List<Widget> _setlistLinks(Score s) {
    final l10n = context.l10n;
    final setlists = [
      for (final l in Library.shared.visibleSetlists)
        if (l.scoreIds.contains(s.id)) l,
    ];
    String position(Setlist l) {
      final at = l.placeOf(setlistIndex(l, s));
      return l10n.scoreMenuPosition(at.number, at.of);
    }

    return [
      if (setlists.isNotEmpty) ...[
        Divider(height: 1, color: EncoreColors.divider),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
          child: Text(
            l10n.scoreMenuInSetlists(setlists.length),
            style: EncoreText.label(color: EncoreColors.textTertiary),
          ),
        ),
        for (final l in setlists)
          _SetlistLink(
            name: l.name,
            position: position(l),
            onTap: () =>
                replaceReader(context, s, setlist: l, continuing: true),
          ),
        const SizedBox(height: 10),
      ],
      SizedBox(
        height: 44,
        child: DashedBox(
          radius: 12,
          color: EncoreColors.fillStrong,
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
                    style: EncoreText.sans(size: TextSize.callout),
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
              color: EncoreColors.setlist,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: TextSize.callout),
              ),
            ),
            Text(
              position,
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.textTertiary,
              ),
            ),
            const SizedBox(width: 8),
            AppIcon(
              TablerIcons.chevron_right,
              size: 10,
              color: EncoreColors.textMuted,
              directional: true,
            ),
          ],
        ),
      ),
    ),
  );
}
