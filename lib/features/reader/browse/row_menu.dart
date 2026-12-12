import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'row_menu_parts.dart';

/// What a row's ⋯ menu can do; scores and setlists share the list. A null
/// action has no item.
class RowMenuActions {
  const RowMenuActions({
    required this.onOpen,
    this.onOpenInNewTab,
    this.onOpenInNewWindow,
    this.onEditDetails,
    this.onAddToSetlist,
    this.onShare,
    this.onDuplicate,
    this.onLibraries,
    this.libraries = '',
    this.onSelectMultiple,
    this.onRemoveFromSetlist,
    this.onDelete,
  });

  /// Opens it from the start: the amber button.
  final VoidCallback onOpen;

  /// The list under the ▾ beside Open (no ▾ without either).
  final VoidCallback? onOpenInNewTab;
  final VoidCallback? onOpenInNewWindow;

  final VoidCallback? onEditDetails;
  final VoidCallback? onAddToSetlist;
  final VoidCallback? onShare;
  final VoidCallback? onDuplicate;

  /// Opens the libraries to put it in; [libraries] names where it is now.
  final VoidCallback? onLibraries;
  final String libraries;
  final VoidCallback? onSelectMultiple;

  /// Takes a score out of the setlist the menu was opened in.
  final VoidCallback? onRemoveFromSetlist;

  /// Deletes it (scores go to the Trash); an Undo toast follows.
  final VoidCallback? onDelete;
}

/// A score's or setlist's ⋯ menu, laid out the same for both: [title] and
/// [detail], Open (with a ▾ for a new tab or window), the shared items,
/// then Remove from setlist and Delete on their own at the bottom.
///
/// With a [side] (the score's pages, the setlist's running order) it is
/// wide: [side] on the left, the items in two columns on the right, and
/// Delete on the bottom edge. Without one it is a single narrow list.
class RowMenu extends StatefulWidget {
  const RowMenu({
    required this.title,
    required this.detail,
    required this.actions,
    this.side,
    super.key,
  });

  static const width = 280.0;

  /// Rough height, for placing it above its button near the bottom.
  static const height = 500.0;

  /// The wide menu's size.
  static const wideWidth = 580.0;
  static const wideHeight = 404.0;

  /// The wide menu's [side] width.
  static const sideWidth = 220.0;

  final String title;
  final String detail;
  final RowMenuActions actions;
  final Widget? side;

  @override
  State<RowMenu> createState() => _RowMenuState();
}

class _RowMenuState extends State<RowMenu> {
  /// The list under the ▾ beside Open is showing.
  bool _more = false;

  final _openLink = LayerLink();

  @override
  Widget build(BuildContext context) {
    final side = widget.side;
    if (side == null) {
      return FrostedPanel(
        width: RowMenu.width,
        padding: const EdgeInsets.all(6),
        child: _body(wide: false),
      );
    }
    return SizedBox(
      height: RowMenu.wideHeight,
      child: FrostedPanel(
        width: RowMenu.wideWidth,
        padding: const EdgeInsets.all(10),
        child: Row(
          spacing: 14,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: RowMenu.sideWidth, child: side),
            Expanded(child: _body(wide: true)),
          ],
        ),
      ),
    );
  }

  Widget _body({required bool wide}) {
    final a = widget.actions;
    final bottom = [
      if (a.onRemoveFromSetlist case final remove?)
        RowMenuItem(
          icon: TablerIcons.playlist_x,
          label: context.l10n.setlistRemovePiece,
          onTap: remove,
        ),
      if (a.onDelete case final delete?)
        RowMenuItem(
          icon: TablerIcons.trash,
          label: context.l10n.commonDelete,
          danger: true,
          onTap: delete,
        ),
    ];
    final items = _items(wide: wide);
    final column = Column(
      mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(),
        Padding(
          padding: EdgeInsets.fromLTRB(wide ? 0 : 4, 12, wide ? 0 : 4, 6),
          child: CompositedTransformTarget(link: _openLink, child: _openRow()),
        ),
        if (items.isNotEmpty) ...[const RowMenuDivider(), ...items],
        if (wide) const Spacer(),
        if (bottom.isNotEmpty) ...[const RowMenuDivider(), ...bottom],
      ],
    );
    // Always a stack, so the items keep their place when the list opens.
    return Stack(
      children: [
        if (wide) Positioned.fill(child: column) else column,
        if (_more) ...[
          // A tap anywhere else in the menu puts the list away.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _more = false),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: CompositedTransformFollower(
              link: _openLink,
              targetAnchor: Alignment.bottomRight,
              followerAnchor: Alignment.topRight,
              offset: const Offset(0, 6),
              child: _moreList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _heading() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.subhead,
            weight: FontWeight.w600,
          ),
        ),
        if (widget.detail.isNotEmpty)
          Text(
            widget.detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
      ],
    ),
  );

  /// Edit details, Add to setlist, Share, Duplicate, Libraries, Select
  /// multiple: one list when narrow (Add to setlist and Libraries with a
  /// chevron, Libraries with where it is), two columns when wide.
  List<Widget> _items({required bool wide}) {
    final l10n = context.l10n;
    final a = widget.actions;
    final items = [
      if (a.onEditDetails case final edit?)
        RowMenuItem(
          icon: TablerIcons.pencil,
          label: l10n.browseEditDetails,
          onTap: edit,
        ),
      if (a.onAddToSetlist case final add?)
        RowMenuItem(
          icon: TablerIcons.playlist_add,
          label: l10n.setlistAddTo,
          more: !wide,
          onTap: add,
        ),
      if (a.onShare case final share?)
        RowMenuItem(
          icon: TablerIcons.share,
          label: l10n.setlistMenuShare,
          onTap: share,
        ),
      if (a.onDuplicate case final duplicate?)
        RowMenuItem(
          icon: TablerIcons.copy,
          label: l10n.commonDuplicate,
          onTap: duplicate,
        ),
      if (a.onLibraries case final libraries?)
        RowMenuItem(
          icon: TablerIcons.books,
          label: l10n.libraryHeading,
          value: wide ? null : a.libraries,
          more: !wide,
          onTap: libraries,
        ),
      if (a.onSelectMultiple case final select?)
        RowMenuItem(
          icon: TablerIcons.checkbox,
          label: l10n.browseSelectMultiple,
          onTap: select,
        ),
    ];
    if (!wide) return items;
    return [
      for (var i = 0; i < items.length; i += 2)
        Row(
          spacing: 4,
          children: [
            Expanded(child: items[i]),
            Expanded(
              child: i + 1 < items.length ? items[i + 1] : const SizedBox(),
            ),
          ],
        ),
    ];
  }

  /// The amber Open, and the ▾ for a new tab or window beside it.
  Widget _openRow() {
    final l10n = context.l10n;
    final a = widget.actions;
    final more = a.onOpenInNewTab != null || a.onOpenInNewWindow != null;
    return Row(
      spacing: 6,
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: Tap(
              onTap: a.onOpen,
              radius: 10,
              color: EncoreColors.amber,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  const AppIcon(
                    TablerIcons.player_play_filled,
                    size: 13,
                    color: EncoreColors.ink,
                  ),
                  Flexible(
                    child: Text(
                      l10n.rowMenuOpen,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.callout,
                        weight: FontWeight.w600,
                        color: EncoreColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (more)
          Tooltip(
            message: l10n.rowMenuOpenMore,
            child: Semantics(
              button: true,
              expanded: _more,
              label: l10n.rowMenuOpenMore,
              excludeSemantics: true,
              child: SizedBox.square(
                dimension: 44,
                child: Tap(
                  onTap: () => setState(() => _more = !_more),
                  radius: 10,
                  color: _more
                      ? EncoreColors.fillActive
                      : EncoreColors.fillRaised,
                  child: Center(
                    child: AppIcon(
                      _more ? TablerIcons.chevron_up : TablerIcons.chevron_down,
                      size: 15,
                      color: EncoreColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Open in new tab and Open in new window, under the ▾.
  Widget _moreList() {
    final l10n = context.l10n;
    final a = widget.actions;
    void Function() pick(VoidCallback action) => () {
      setState(() => _more = false);
      action();
    };
    return Container(
      width: 230,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1D23),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EncoreColors.border),
        boxShadow: const [
          BoxShadow(
            color: EncoreColors.scrim,
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (a.onOpenInNewTab case final tab?)
            RowMenuItem(
              icon: TablerIcons.browser_plus,
              label: l10n.rowMenuOpenInNewTab,
              onTap: pick(tab),
            ),
          if (a.onOpenInNewWindow case final window?)
            RowMenuItem(
              icon: TablerIcons.app_window,
              label: l10n.rowMenuOpenInNewWindow,
              onTap: pick(window),
            ),
        ],
      ),
    );
  }
}
