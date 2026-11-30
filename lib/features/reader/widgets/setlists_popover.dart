import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../library/library_view.dart';
import '../../library/widgets/scores_header.dart';
import '../../library/widgets/setlist_list_row.dart';
import '../reader_screen.dart';
import 'list_popover_panel.dart';
import 'popover_controls.dart';

/// All setlists, laid out like the Scores popover (list or compact), under
/// the toolbar's setlists button. Opening a setlist opens its current score
/// (the first one, unless it is the setlist being played).
class SetlistsPopover extends StatefulWidget {
  const SetlistsPopover({
    required this.current,
    required this.top,
    required this.onDismiss,
    super.key,
  });

  /// The score open in the reader.
  final Score current;

  /// Distance from the top of the screen to the popover.
  final double top;
  final VoidCallback onDismiss;

  @override
  State<SetlistsPopover> createState() => _SetlistsPopoverState();
}

class _SetlistsPopoverState extends State<SetlistsPopover> {
  ScoreLayout _layout = ScoreLayout.list;
  String _query = '';

  /// Setlists whose name or description contains the search text.
  List<Setlist> get _visible {
    final q = _query.toLowerCase();
    return [
      for (final l in sampleSetlists)
        if ('${l.name} ${l.meta}'.toLowerCase().contains(q)) l,
    ];
  }

  void _open(Setlist l) {
    final scores = l.scores;
    if (scores.isEmpty) return;
    final s = scores[l.active ? l.position - 1 : 0];
    if (s.id == widget.current.id) {
      widget.onDismiss();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ReaderScreen(score: s)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = _layout == ScoreLayout.compact;
    final setlists = _visible;
    return ListPopoverPanel(
      top: widget.top,
      header: ScoresHeader(
        title: 'Setlists',
        count: setlists.length,
        layout: _layout,
        onLayout: (l) => setState(() => _layout = l),
        layouts: const [ScoreLayout.list, ScoreLayout.compact],
        layoutBesideTitle: true,
        // Creating setlists isn't built yet (the library's "New setlist"
        // card is a placeholder too).
        action: PopoverCreateButton(label: 'New setlist', onTap: (_) {}),
        toolbar: PopoverSearchField(
          hint: 'Search setlists…',
          onSearch: (q) => setState(() => _query = q),
        ),
      ),
      list: SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          ListPopoverPanel.pad,
          0,
          ListPopoverPanel.pad,
          20,
        ),
        sliver: SliverList.separated(
          itemCount: setlists.length,
          separatorBuilder: (_, _) => SizedBox(height: compact ? 2 : 4),
          itemBuilder: (_, i) => SetlistListRow(
            setlist: setlists[i],
            compact: compact,
            onTap: () => _open(setlists[i]),
          ),
        ),
      ),
    );
  }
}
