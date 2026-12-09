import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/window_mode.dart';
import '../../library/library_actions.dart';
import 'menu_page_preview.dart';
import 'row_menu_parts.dart';

/// A score row's ⋯ menu in the Scores popover (also a long press on the
/// row): add the score to a setlist or choose its libraries (each opens
/// its picker in the menu's place), edit its metadata (which opens the
/// Metadata popup), open it in a new tab or window, or start selecting
/// more scores with it.
///
/// [wide], where there is room, puts the score's pages on the left
/// ([MenuPagePreview]) and, along the bottom, every way to open it: Open
/// on the page showing, New tab and New window (also on that page).
/// Narrow, it is a plain list with a Preview item instead.
class ScoreRowMenu extends StatefulWidget {
  const ScoreRowMenu({
    required this.score,
    required this.onAddTo,
    required this.onEditMetadata,
    this.wide = false,
    this.onLibraries,
    this.onOpen,
    this.onPreview,
    this.onNewTab,
    this.onNewWindow,
    this.onSelect,
    this.onRemove,
    super.key,
  });

  static const width = 260.0;

  /// Rough height, for placing it above its button near the bottom.
  static const height = 360.0;

  /// The [wide] menu's size.
  static const wideWidth = 540.0;
  static const wideHeight = 404.0;

  final Score score;
  final bool wide;
  final VoidCallback onAddTo;
  final VoidCallback onEditMetadata;

  /// Opens the libraries to put the score in (no item without it, or
  /// while there is only one library).
  final VoidCallback? onLibraries;

  /// Opens the score on a 0-based page (the [wide] menu's Open button and
  /// a tap on its page). No preview, and so no wide layout, without it.
  final ValueChanged<int>? onOpen;

  /// A look through the score's pages: the narrow menu's Preview item (no
  /// item without it).
  final VoidCallback? onPreview;

  /// Opens the score in a new reader tab (no item without it).
  final VoidCallback? onNewTab;

  /// Opens the score in a window of its own, on a 0-based page (null:
  /// where it was left). No item without it.
  final ValueChanged<int?>? onNewWindow;

  /// Starts select mode with this score selected.
  final VoidCallback? onSelect;

  /// Takes the score out of the setlist the menu was opened in (no item
  /// without it).
  final VoidCallback? onRemove;

  @override
  State<ScoreRowMenu> createState() => _ScoreRowMenuState();
}

class _ScoreRowMenuState extends State<ScoreRowMenu> {
  /// The wide menu's page showing.
  int _page = 0;

  bool get _wide => widget.wide && widget.onOpen != null;

  @override
  Widget build(BuildContext context) {
    if (!_wide) {
      return FrostedPanel(
        width: ScoreRowMenu.width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RowMenuCaption(widget.score.title),
            ..._items(wide: false),
          ],
        ),
      );
    }
    final open = widget.onOpen!;
    return SizedBox(
      height: ScoreRowMenu.wideHeight,
      child: FrostedPanel(width: ScoreRowMenu.wideWidth, child: _wideRow(open)),
    );
  }

  Widget _wideRow(ValueChanged<int> open) {
    final l10n = context.l10n;
    final score = widget.score;
    return Row(
      spacing: 14,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 236,
          child: MenuPagePreview(
            score: score,
            page: _page,
            onPage: (p) => setState(() => _page = p),
            onOpen: () => open(_page),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RowMenuHeading(
                title: score.title,
                detail: [
                  if (score.composer.isNotEmpty) score.composer,
                  l10n.browsePagesShort(score.pages),
                ].join(' · '),
              ),
              ..._items(wide: true),
              const Spacer(),
              RowMenuOpenRow(
                label: l10n.browseOpenOnPage(_page + 1),
                onOpen: () => open(_page),
                onNewTab: widget.onNewTab,
                onNewWindow: switch (widget.onNewWindow) {
                  final window? => () => window(_page),
                  null => null,
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The items, in the order: organize (setlist, libraries, metadata),
  /// then the ways to open it (narrow only: wide has them along the
  /// bottom), then Select multiple.
  List<Widget> _items({required bool wide}) {
    final l10n = context.l10n;
    final w = widget;
    // A score window only reads the library: Preview and the ways to open.
    final edits = !WindowMode.scoreWindow;
    final libraries = Library.shared.hasOneLibrary ? null : w.onLibraries;
    return [
      if (edits) ...[
        RowMenuItem(
          icon: TablerIcons.playlist_add,
          label: l10n.setlistAddTo,
          more: true,
          onTap: w.onAddTo,
        ),
        if (libraries != null)
          RowMenuItem(
            icon: TablerIcons.books,
            label: l10n.libraryHeading,
            value: libraryNames(l10n, w.score.libraries),
            more: true,
            onTap: libraries,
          ),
        RowMenuItem(
          icon: TablerIcons.pencil,
          label: l10n.browseEditMetadata,
          onTap: w.onEditMetadata,
        ),
      ],
      if (!wide) ...[
        if (w.onPreview case final p?)
          RowMenuItem(
            icon: TablerIcons.eye,
            label: l10n.browsePreview,
            onTap: p,
          ),
        if (w.onNewTab case final open?)
          RowMenuItem(
            icon: TablerIcons.browser_plus,
            label: l10n.tabsNew,
            onTap: open,
          ),
        if (w.onNewWindow case final open?)
          RowMenuItem(
            icon: TablerIcons.app_window,
            label: l10n.scoreWindowOpen,
            onTap: () => open(null),
          ),
      ],
      if (w.onSelect case final select? when edits)
        RowMenuItem(
          icon: TablerIcons.checkbox,
          label: l10n.browseSelectMultiple,
          onTap: select,
        ),
      if (w.onRemove case final remove? when edits)
        RowMenuItem(
          icon: TablerIcons.playlist_x,
          label: l10n.setlistRemovePiece,
          danger: true,
          onTap: remove,
        ),
    ];
  }
}
