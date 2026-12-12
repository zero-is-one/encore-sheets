import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../share/widgets/text_segmented.dart';
import '../browse/list_popover_panel.dart';
import '../setlist_dropdown/setlist_dropdown.dart';
import 'score_dropdown.dart';

/// The reader's title dropdown while reading a setlist: two tabs, This
/// score and Setlist. This score is the [ScoreDropdown] exactly as it
/// looks outside a setlist, with the switcher on top; Setlist is the
/// running order ([SetlistDropdown]). The switcher stays in one place under
/// the title while the panel around it changes.
///
/// It opens on Setlist, then on whichever tab was used last. The Setlist
/// tab stays built while hidden, so its search and filters stay put.
/// Outside a setlist the reader shows [ScoreDropdown] alone, with no tabs.
class TitleDropdown extends StatefulWidget {
  const TitleDropdown({
    required this.score,
    required this.setlist,
    required this.slot,
    required this.top,
    required this.onPickPiece,
    required this.onEditScore,
    required this.onEditSetlist,
    required this.onEdited,
    required this.onDismiss,
    super.key,
  });

  /// The open score.
  final Score score;

  /// The setlist as the reader is reading it.
  final Setlist setlist;

  /// The open piece's slot in [setlist].
  final int slot;

  /// Distance from the top of the screen to the dropdown.
  final double top;

  final ValueChanged<int> onPickPiece;
  final ValueChanged<Score> onEditScore;
  final ValueChanged<Setlist> onEditSetlist;
  final ValueChanged<int> onEdited;
  final VoidCallback onDismiss;

  @override
  State<TitleDropdown> createState() => _TitleDropdownState();
}

class _TitleDropdownState extends State<TitleDropdown> {
  bool _onScore = false;

  void _show({required bool score}) => setState(() => _onScore = score);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Both panels are the same width, and the switcher spans it.
    final tabs = TextSegmented(
      options: [l10n.titleDropdownScoreTab, l10n.titleDropdownSetlistTab],
      selected: _onScore ? 0 : 1,
      onSelect: (i) => _show(score: i == 0),
    );
    // The Setlist tab's panel is centered under the title, its frame
    // reaching the screen's right edge for its menus (see
    // ListPopoverPanel).
    final left = math.max(
      0.0,
      (MediaQuery.sizeOf(context).width -
              ListPopoverPanel.sizeOf(context, widget.top).width) /
          2,
    );
    return Stack(
      children: [
        Offstage(
          offstage: _onScore,
          child: TickerMode(
            enabled: !_onScore,
            child: ExcludeFocus(
              excluding: _onScore,
              child: Padding(
                padding: EdgeInsets.only(left: left),
                child: SetlistDropdown(
                  setlist: widget.setlist,
                  slot: widget.slot,
                  top: widget.top,
                  tabs: tabs,
                  onPickPiece: widget.onPickPiece,
                  onEditScore: widget.onEditScore,
                  onEditSetlist: widget.onEditSetlist,
                  onEdited: widget.onEdited,
                  onDismiss: widget.onDismiss,
                ),
              ),
            ),
          ),
        ),
        if (_onScore)
          Align(
            alignment: Alignment.topCenter,
            child: ScoreDropdown(
              score: widget.score,
              tabs: tabs,
              reading: widget.setlist,
              onReading: () => _show(score: false),
              onEdit: () => widget.onEditScore(widget.score),
              onDismiss: widget.onDismiss,
              onEditSetlist: widget.onEditSetlist,
            ),
          ),
      ],
    );
  }
}
