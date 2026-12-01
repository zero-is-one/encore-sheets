import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../open_reader.dart';
import 'browse_header.dart';
import 'browse_models.dart';
import 'filters/filter_drawer.dart';
import 'filters/setlist_filter_drawer.dart';
import 'filters/setlist_filters.dart';
import 'list_popover_panel.dart';
import 'popover_controls.dart';
import 'setlist_list_row.dart';
import 'setlist_row_menu.dart';

/// All setlists, laid out like the Scores popover (list or compact), under
/// the toolbar's setlists button. Opening a setlist reads from it, starting
/// at its current score (the first one, unless it is the setlist being
/// played).
class SetlistsPopover extends StatefulWidget {
  const SetlistsPopover({
    required this.setlist,
    required this.top,
    required this.onDismiss,
    this.onEdit,
    this.onShare,
    super.key,
  });

  /// The setlist the reader is reading from, if any.
  final Setlist? setlist;

  /// Opens the setlist editor on a setlist, or on a new one (null).
  final ValueChanged<Setlist?>? onEdit;
  final ValueChanged<Setlist>? onShare;

  /// Distance from the top of the screen to the popover.
  final double top;
  final VoidCallback onDismiss;

  @override
  State<SetlistsPopover> createState() => _SetlistsPopoverState();
}

class _SetlistsPopoverState extends State<SetlistsPopover> {
  @override
  void initState() {
    super.initState();
    Library.shared.addListener(_libraryChanged);
  }

  void _libraryChanged() => setState(() {});

  @override
  void dispose() {
    Library.shared.removeListener(_libraryChanged);
    super.dispose();
  }

  ListLayout _layout = ListLayout.list;
  String _query = '';
  SetlistFilters _filters = SetlistFilters.none;
  bool _filtersOpen = false;

  /// A row's open ⋯ menu, anchored to its button.
  ({Rect anchor, Setlist setlist})? _menu;

  /// Setlists that pass the filters and whose name or description contains
  /// the search text.
  List<Setlist> get _visible {
    final q = _query.toLowerCase();
    final now = DateTime.now();
    return [
      for (final l in Library.shared.setlists)
        if (_filters.matches(l, now: now) &&
            '${l.name} ${l.meta}'.toLowerCase().contains(q))
          l,
    ];
  }

  void _setFilters(SetlistFilters f) => setState(() => _filters = f);

  void _open(Setlist l) {
    final scores = l.scores;
    if (scores.isEmpty) return;
    // Already reading this setlist: stay on the current score.
    if (widget.setlist?.id == l.id) {
      widget.onDismiss();
      return;
    }
    final at = l.active ? (l.position - 1).clamp(0, scores.length - 1) : 0;
    replaceReader(context, scores[at], setlist: l);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final compact = _layout == ListLayout.compact;
    final setlists = _visible;
    return ListPopoverPanel(
      top: widget.top,
      header: BrowseHeader(
        title: l10n.setlistsTitle,
        count: setlists.length,
        layout: _layout,
        onLayout: (l) => setState(() => _layout = l),
        action: PopoverCreateButton(
          label: l10n.setlistNew,
          onTap: (_) => widget.onEdit?.call(null),
        ),
        searchHint: l10n.setlistSearchHint,
        onSearch: (q) => setState(() => _query = q),
        onFilters: () => setState(() => _filtersOpen = true),
        filtersOpen: _filtersOpen,
        activeFilters: setlistActiveFilters(
          l10n: l10n,
          filters: _filters,
          onChange: _setFilters,
        ),
        onClearFilters: () => _setFilters(SetlistFilters.none),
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
            onMenu: (r) =>
                setState(() => _menu = (anchor: r, setlist: setlists[i])),
          ),
        ),
      ),
      overlays: [
        ..._menuLayer(),
        if (_filtersOpen)
          ...filterDrawerLayer(
            panel: ListPopoverPanel.sizeOf(context, widget.top),
            sections: setlistFilterSections(
              l10n: l10n,
              setlists: Library.shared.setlists,
              filters: _filters,
              onChange: _setFilters,
            ),
            showLabel: l10n.setlistFilterShow(setlists.length),
            onReset: _filters.isEmpty
                ? null
                : () => _setFilters(SetlistFilters.none),
            onClose: () => setState(() => _filtersOpen = false),
          ),
      ],
    );
  }

  List<Widget> _menuLayer() {
    final menu = _menu;
    final box = context.findRenderObject() as RenderBox?;
    if (menu == null || box == null) return const [];
    void close() => setState(() => _menu = null);
    final at = box.globalToLocal(menu.anchor.bottomRight);
    return [
      Positioned.fill(
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: close),
      ),
      Positioned(
        left: math.max(8, at.dx - SetlistRowMenu.width),
        top: at.dy + 6,
        child: SetlistRowMenu(
          setlist: menu.setlist,
          onEdit: () {
            close();
            widget.onEdit?.call(menu.setlist);
          },
          onShare: () {
            close();
            widget.onShare?.call(menu.setlist);
          },
          onDuplicate: () {
            close();
            Library.shared.duplicateSetlist(menu.setlist);
          },
          onDelete: () {
            close();
            Library.shared.deleteSetlist(menu.setlist.id);
          },
        ),
      ),
    ];
  }
}
