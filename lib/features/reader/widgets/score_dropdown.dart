import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../browse/list_popover_panel.dart';
import '../open_reader.dart';
import 'score_menus.dart';
import 'score_summary.dart';

/// The reader's title dropdown for the open score: the score on top
/// ([ScoreSummary], with the edit button), then the setlists the score is
/// in (tapping one reads the score from it) and "Add to setlist…".
///
/// Outside a setlist this is the whole dropdown. In one it is the This
/// score tab (see TitleDropdown), looking just the same under the [tabs];
/// tapping the setlist being read ([reading]) calls [onReading] instead.
class ScoreDropdown extends StatefulWidget {
  const ScoreDropdown({
    required this.score,
    required this.onEdit,
    required this.onDismiss,
    this.tabs,
    this.reading,
    this.onReading,
    this.onEditSetlist,
    super.key,
  });

  static const _pad = ListPopoverPanel.pad;

  final Score score;

  /// The This score | Setlist switcher, on top, the panel's full width.
  final Widget? tabs;

  /// The setlist the score is open from, and what tapping its link does.
  final Setlist? reading;
  final VoidCallback? onReading;
  final VoidCallback onEdit;
  final VoidCallback onDismiss;

  /// Opens a setlist in the setlist editor (one made with New setlist
  /// with this).
  final ValueChanged<Setlist>? onEditSetlist;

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
      return AddToSetlistMenu(
        scoreIds: [s.id],
        onDone: widget.onDismiss,
        onCreated: widget.onEditSetlist,
      );
    }
    return FrostedPanel(
      // As wide as the Setlist tab's panel, in a setlist or not.
      width: ListPopoverPanel.sizeOf(context, 0).width,
      // Under tabs, their top edge sits where the Setlist tab has it.
      padding: EdgeInsets.fromLTRB(
        ScoreDropdown._pad,
        widget.tabs == null ? ScoreDropdown._pad : 20,
        ScoreDropdown._pad,
        ScoreDropdown._pad,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.tabs case final tabs?) ...[
            tabs,
            const SizedBox(height: 14),
          ],
          ScoreSummary(score: s, onEdit: widget.onEdit),
          const SizedBox(height: 14),
          ..._setlistLinks(s),
        ],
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
            position: l10n.scoreMenuPosition(
              setlistIndex(l, s) + 1,
              l.scoreIds.length,
            ),
            onTap: switch (widget.onReading) {
              final show? when l.id == widget.reading?.id => show,
              _ => () => replaceReader(
                context,
                s,
                setlist: l,
                continuing: true,
              ),
            },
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
              color: EncoreColors.amber,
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
