import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/window_mode.dart';
import '../../library/library_actions.dart';
import 'row_menu_parts.dart';
import 'setlist_running_order.dart';

/// A setlist row's ⋯ menu in the Setlists popover (also a long press on
/// the row): edit it in the setlist editor, share, duplicate, choose its
/// library (which opens the libraries in the menu's place), start
/// selecting more setlists with it, or delete it.
///
/// [wide], where there is room, puts its running order on the left and,
/// along the bottom, Open (at the score picked in the running order) and
/// New tab, like a score row's wide menu. Narrow, it is a plain list
/// with New tab first.
class SetlistRowMenu extends StatefulWidget {
  const SetlistRowMenu({
    required this.setlist,
    required this.onEdit,
    required this.onShare,
    required this.onDuplicate,
    required this.onDelete,
    this.wide = false,
    this.onLibrary,
    this.onOpen,
    this.onNewTab,
    this.onSelect,
    super.key,
  });

  static const width = 260.0;

  /// Rough height, for placing it above its button near the bottom.
  static const height = 360.0;

  /// The [wide] menu's size (as a score row's).
  static const wideWidth = 540.0;
  static const wideHeight = 404.0;

  final Setlist setlist;
  final bool wide;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDuplicate;

  /// Deletes the setlist (at once; the popover shows an Undo toast).
  final VoidCallback onDelete;

  /// Opens the libraries to move it to (no item without it, or while
  /// there is only one library).
  final VoidCallback? onLibrary;

  /// Reads the setlist from a slot of its running order (the [wide]
  /// menu's Open). No wide layout without it.
  final ValueChanged<int>? onOpen;

  /// Opens the setlist in a new reader tab (no item without it).
  final VoidCallback? onNewTab;

  /// Starts select mode with this setlist selected.
  final VoidCallback? onSelect;

  /// Whether [setlist] gets the wide menu, given room for it: only with
  /// [onOpen] and a score to open.
  static bool canBeWide(Setlist setlist, {required bool canOpen}) =>
      canOpen && setlist.resumeEntry != null;

  @override
  State<SetlistRowMenu> createState() => _SetlistRowMenuState();
}

class _SetlistRowMenuState extends State<SetlistRowMenu> {
  /// The wide menu's picked slot: where Open starts.
  late int _slot = widget.setlist.resumeEntry?.slot ?? 0;

  bool get _wide =>
      widget.wide &&
      SetlistRowMenu.canBeWide(widget.setlist, canOpen: widget.onOpen != null);

  @override
  Widget build(BuildContext context) {
    if (!_wide) {
      return FrostedPanel(
        width: SetlistRowMenu.width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RowMenuCaption(widget.setlist.name),
            if (widget.onNewTab case final open?)
              RowMenuItem(
                icon: TablerIcons.browser_plus,
                label: context.l10n.tabsNew,
                onTap: open,
              ),
            ..._items(),
          ],
        ),
      );
    }
    return SizedBox(
      height: SetlistRowMenu.wideHeight,
      child: FrostedPanel(width: SetlistRowMenu.wideWidth, child: _wideRow()),
    );
  }

  Widget _wideRow() {
    final l10n = context.l10n;
    final setlist = widget.setlist;
    final open = widget.onOpen!;
    return Row(
      spacing: 14,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 236,
          child: SetlistRunningOrder(
            setlist: setlist,
            slot: _slot,
            onSlot: (s) => setState(() => _slot = s),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RowMenuHeading(
                title: setlist.name,
                detail: [
                  l10n.setlistRowScoreCount(setlist.scoreIds.length),
                  if (!Library.shared.hasOneLibrary)
                    setlistLibraryName(l10n, setlist.library),
                ].join(' · '),
              ),
              ..._items(),
              const Spacer(),
              RowMenuOpenRow(
                label: l10n.setlistOpenAt(_slot + 1),
                onOpen: () => open(_slot),
                onNewTab: widget.onNewTab,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Edit, Share, Duplicate, Library, Select multiple, then Delete (in a
  /// score window, which only reads the library: Share alone).
  List<Widget> _items() {
    final l10n = context.l10n;
    final w = widget;
    final share = RowMenuItem(
      icon: TablerIcons.share,
      label: l10n.setlistMenuShare,
      onTap: w.onShare,
    );
    if (WindowMode.scoreWindow) return [share];
    final library = Library.shared.hasOneLibrary ? null : w.onLibrary;
    return [
      RowMenuItem(
        icon: TablerIcons.pencil,
        label: l10n.setlistMenuEdit,
        onTap: w.onEdit,
      ),
      share,
      RowMenuItem(
        icon: TablerIcons.copy,
        label: l10n.commonDuplicate,
        onTap: w.onDuplicate,
      ),
      if (library != null)
        RowMenuItem(
          icon: TablerIcons.books,
          label: l10n.setlistMenuLibrary,
          value: setlistLibraryName(l10n, w.setlist.library),
          more: true,
          onTap: library,
        ),
      if (w.onSelect case final select?)
        RowMenuItem(
          icon: TablerIcons.checkbox,
          label: l10n.browseSelectMultiple,
          onTap: select,
        ),
      RowMenuItem(
        icon: TablerIcons.trash,
        label: l10n.setlistMenuDelete,
        danger: true,
        onTap: w.onDelete,
      ),
    ];
  }
}
