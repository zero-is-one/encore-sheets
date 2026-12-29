import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../ensemble/shared/shared_scores.dart';
import '../../library/widgets/library_options.dart';
import '../browse/add_to_setlist_menu.dart';
import '../browse/delete_with_undo.dart';
import '../browse/duplicate_score_action.dart';
import '../browse/list_popover_panel.dart';
import '../browse/row_menu.dart';
import '../browse/row_menu_parts.dart';
import '../browse/score_row_menu.dart';
import '../open_reader.dart';
import '../search/recent_searches.dart';
import 'score_setlists.dart';
import 'title_menu_parts.dart';

/// What the title dropdown shows.
enum _View {
  /// The score's menu.
  menu,

  /// Every setlist it's in, in the menu's items' place.
  setlists,

  /// The Add to setlist picker, instead of the menu.
  addTo,

  /// The libraries to put it in, instead of the menu.
  libraries,
}

/// What the score's menu needs while a setlist is read, where it is one of
/// the title dropdown's two views: the setlist's [id], the [tabs] in the
/// place of the score's name, and [onShow] to go to the setlist.
/// [onRemove] takes the score out of it (null when it can't be), and
/// [onDelete] also moves the reader on.
typedef ScoreInSetlist = ({
  String id,
  Widget tabs,
  VoidCallback onShow,
  VoidCallback? onRemove,
  VoidCallback onDelete,
});

/// The reader's title dropdown for the open score: its name, then the ⋯
/// menu its row has in the Scores popover ([ScoreRowMenu], wide where
/// there's room), without Open, and with the setlists the score is in
/// ([ScoreSetlists]; tapping one reads the score from it).
///
/// While a setlist is read, SetlistDropdown shows it as its Score view
/// ([inSetlist]). It scrolls when it's taller than the room under [top].
class ScoreDropdown extends StatefulWidget {
  const ScoreDropdown({
    required this.score,
    required this.onEdit,
    required this.onDismiss,
    this.onShare,
    this.onNewTab,
    this.onNewWindow,
    this.onEditSetlist,
    this.inSetlist,
    this.top = 0,
    super.key,
  });

  /// Its least width, where the screen has it: room for the pages beside
  /// two columns of items.
  static const minWidth = RowMenu.wideWidth;

  /// The least width and height with the pages beside the items.
  static const _besideWidth = 540.0;
  static const _besideHeight =
      TitleMenuScorePanel.headingHeight + RowMenu.wideMinHeight + 24;

  final Score score;

  final VoidCallback onEdit;
  final VoidCallback onDismiss;
  final VoidCallback? onShare;
  final VoidCallback? onNewTab;

  /// No item without it.
  final VoidCallback? onNewWindow;

  /// Opens a setlist in the setlist editor (one made with New setlist
  /// with this).
  final ValueChanged<Setlist>? onEditSetlist;

  final ScoreInSetlist? inSetlist;

  /// Distance from the top of the screen to the dropdown.
  final double top;

  @override
  State<ScoreDropdown> createState() => _ScoreDropdownState();
}

class _ScoreDropdownState extends State<ScoreDropdown> with ReopenAware {
  _View _view = _View.menu;

  /// Bumped to show the menu's pages from the first again.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    Library.shared.addListener(rebuildWhenShown);
  }

  @override
  void dispose() {
    Library.shared.removeListener(rebuildWhenShown);
    super.dispose();
  }

  /// Opens on the menu again, however it was left.
  @override
  void reopened() {
    _view = _View.menu;
    _generation++;
  }

  void _show(_View view) => setState(() => _view = view);

  /// Shuts the dropdown, then runs [f].
  VoidCallback _then(VoidCallback f) => () {
    widget.onDismiss();
    f();
  };

  void _read(Setlist l) {
    if (widget.inSetlist case final reading? when reading.id == l.id) {
      return reading.onShow();
    }
    RecentSearches.shared.openedSetlist(l.id);
    replaceReader(context, widget.score, setlist: l, continuing: true);
  }

  @override
  Widget build(BuildContext context) {
    final room = ListPopoverPanel.sizeOf(
      context,
      widget.top,
      minWidth: ScoreDropdown.minWidth,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: room.height),
      child: switch (_view) {
        _View.addTo => SizedBox(
          width: room.width,
          child: AddToSetlistMenu(
            scoreIds: [widget.score.id],
            size: room,
            onDone: widget.onDismiss,
            onBack: () => _show(_View.menu),
            onCreated: widget.onEditSetlist,
          ),
        ),
        _View.libraries => RowMenuLibraries(
          options: SingleChildScrollView(
            child: ScoreLibraryOptions(scoreIds: [widget.score.id]),
          ),
        ),
        _View.menu || _View.setlists => _menu(context, room),
      },
    );
  }

  /// [menu] under the score's name, or the setlist's tabs.
  Widget _panel(Score s, Size room, VoidCallback? onShare, Widget menu) =>
      TitleMenuScorePanel(
        width: room.width,
        heading:
            widget.inSetlist?.tabs ??
            TitleMenuScoreName(
              title: s.title,
              detail: scoreMenuDetail(context.l10n, s),
            ),
        onShare: onShare,
        child: menu,
      );

  Widget _menu(BuildContext context, Size room) {
    final s = Library.shared.tryById(widget.score.id) ?? widget.score;
    final wide =
        room.width >= ScoreDropdown._besideWidth &&
        room.height >= ScoreDropdown._besideHeight;
    final key = ValueKey((s.id, _generation));
    // One shared for an Ensemble session isn't the library's.
    if (SharedScores.has(s)) {
      return _panel(
        s,
        room,
        null,
        ScoreRowMenu(
          key: key,
          score: s,
          wide: wide,
          bare: true,
          below: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Text(
              context.l10n.ensembleSharedOnly(
                SharedScores.shared.leaderOf(s.id) ?? '',
              ),
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
        ),
      );
    }
    final inSetlist = widget.inSetlist;
    final setlists = setlistsWith(s);
    final listing =
        _view == _View.setlists && setlists.length > ScoreSetlists.most;
    return _panel(
      s,
      room,
      widget.onShare,
      ScoreRowMenu(
        key: key,
        score: s,
        wide: wide,
        bare: true,
        onNewTab: widget.onNewTab,
        onNewWindow: widget.onNewWindow,
        onEditMetadata: widget.onEdit,
        onAddTo: () => _show(_View.addTo),
        onDuplicate: _then(
          () => unawaited(duplicateScoreOrToast(context, s, say: true)),
        ),
        onLibraries: () => _show(_View.libraries),
        onRemove: inSetlist?.onRemove,
        onDelete:
            inSetlist?.onDelete ??
            _then(() => trashScoresWithUndo(context, {s.id})),
        below: setlists.isEmpty
            ? null
            : ScoreSetlists(
                score: s,
                setlists: setlists,
                recent: RecentSearches.shared.setlistIds,
                wide: wide,
                onOpen: _read,
                onMore: () => _show(_View.setlists),
              ),
        over: listing
            ? ScoreSetlistList(
                score: s,
                setlists: setlists,
                wide: wide,
                onOpen: _read,
                onBack: () => _show(_View.menu),
              )
            : null,
      ),
    );
  }
}
