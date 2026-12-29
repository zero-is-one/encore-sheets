import 'dart:math' as math;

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
    this.onOpen,
    this.onOpenInNewTab,
    this.onOpenInNewWindow,
    this.onEditDetails,
    this.onAddToSetlist,
    this.onMoveToFolder,
    this.onShare,
    this.onDuplicate,
    this.onLibraries,
    this.libraries = '',
    this.onSelectMultiple,
    this.onRemoveFromSetlist,
    this.onDelete,
  });

  /// Opens it from the start: the amber button. Null for one already open.
  final VoidCallback? onOpen;

  /// Side by side right under Open when wide.
  final VoidCallback? onOpenInNewTab;
  final VoidCallback? onOpenInNewWindow;

  final VoidCallback? onEditDetails;
  final VoidCallback? onAddToSetlist;

  /// Opens the folders to move a setlist to.
  final VoidCallback? onMoveToFolder;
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
/// [detail] with Share in the corner, Open, Open in tab and Open in
/// window, the shared items, then Remove from setlist and Delete on their own at the bottom.
///
/// With a [side] (the score's pages, the setlist's running order) it is
/// wide: [side] on the left, the items in two columns on the right, and
/// Delete on the bottom edge; the items set its height and [side] fills
/// it. Without one it is a single narrow list.
///
/// [below] goes under the items; [over] takes the place of everything but
/// [side], in the room it had, for a longer list to scroll in.
///
/// [bare], it has no heading (so no Share) and no panel around it, and
/// takes the width it's given: the reader's title menu has its own.
class RowMenu extends StatelessWidget {
  const RowMenu({
    required this.title,
    required this.detail,
    required this.actions,
    this.side,
    this.below,
    this.over,
    this.bare = false,
    super.key,
  });

  static const width = 280.0;

  /// Rough height, for placing it above its button near the bottom.
  static const height = 550.0;

  static const wideWidth = 580.0;

  /// The room the wide menu needs: its height with every item.
  static const wideHeight = 448.0;

  /// The wide menu's least height: a portrait page fills [side]'s width.
  static const wideMinHeight = 356.0;

  /// The same without the panel's padding.
  static const _bareMinHeight = 336.0;

  /// The wide menu's [side] width, and the gap beside it.
  static const sideWidth = 220.0;
  static const _sideGap = 14.0;

  final String title;
  final String detail;
  final RowMenuActions actions;
  final Widget? side;
  final Widget? below;
  final Widget? over;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final side = this.side;
    if (side == null) {
      final list = _under(
        SingleChildScrollView(child: _body(context, wide: false)),
      );
      if (bare) return list;
      // Scrolls where the popover is too short for all of it.
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: math.max(0, MediaQuery.sizeOf(context).height - 16),
        ),
        child: FrostedPanel(
          width: RowMenu.width,
          padding: const EdgeInsets.all(6),
          child: list,
        ),
      );
    }
    if (bare) {
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: RowMenu._bareMinHeight),
          child: _beside(context, side),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: RowMenu.wideMinHeight),
      child: FrostedPanel(
        width: RowMenu.wideWidth,
        padding: const EdgeInsets.all(10),
        child: _beside(context, side),
      ),
    );
  }

  /// The wide menu: [side], and the items beside it.
  Widget _beside(BuildContext context, Widget side) => Stack(
    // Hands the least height on to the items.
    fit: StackFit.passthrough,
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.only(
          start: RowMenu.sideWidth + _sideGap,
        ),
        child: _under(_body(context, wide: true)),
      ),
      PositionedDirectional(
        start: 0,
        top: 0,
        bottom: 0,
        width: RowMenu.sideWidth,
        child: side,
      ),
    ],
  );

  /// [body] with [over] on top, if any: hidden then, but keeping its size.
  Widget _under(Widget body) => Stack(
    fit: StackFit.passthrough,
    children: [
      Visibility(
        visible: over == null,
        maintainState: true,
        maintainAnimation: true,
        maintainSize: true,
        child: body,
      ),
      if (over case final over?) Positioned.fill(child: over),
    ],
  );

  Widget _body(BuildContext context, {required bool wide}) {
    final a = actions;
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
    final items = _items(context, wide: wide);
    return Column(
      mainAxisSize: MainAxisSize.min,
      // Where the menu is taller than its items, the room goes above the
      // bottom ones.
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!bare) _heading(context),
            if (actions.onOpen case final open?)
              Padding(
                padding: EdgeInsets.fromLTRB(wide ? 0 : 4, 12, wide ? 0 : 4, 6),
                child: _openButton(context, open),
              )
            else if (!bare)
              const SizedBox(height: 6),
            if (items.isNotEmpty) ...[
              if (!bare) const RowMenuDivider(),
              ...items,
            ],
            if (below case final below?) ...[const RowMenuDivider(), below],
          ],
        ),
        if (bottom.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [const RowMenuDivider(), ...bottom],
          ),
      ],
    );
  }

  /// The title and detail, with Share in the top right corner.
  Widget _heading(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.subhead,
                  weight: FontWeight.w600,
                ),
              ),
              if (detail.isNotEmpty)
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ),
                ),
            ],
          ),
        ),
      ),
      if (actions.onShare case final share?)
        RoundIconButton(
          icon: TablerIcons.share,
          tooltip: context.l10n.setlistMenuShare,
          size: 36,
          iconSize: 16,
          background: Colors.transparent,
          foreground: EncoreColors.textPrimary,
          onTap: share,
        ),
    ],
  );

  /// Open in tab, Open in window, Edit details, Add to setlist, Move to
  /// folder (setlists), Duplicate, Libraries, Select multiple: one list
  /// when narrow (those that open a list with a chevron, Libraries with
  /// where it is), two columns when wide.
  List<Widget> _items(BuildContext context, {required bool wide}) {
    final l10n = context.l10n;
    final a = actions;
    final items = [
      if (a.onOpenInNewTab case final tab?)
        RowMenuItem(
          icon: TablerIcons.browser_plus,
          label: l10n.rowMenuOpenInNewTab,
          onTap: tab,
        ),
      if (a.onOpenInNewWindow case final window?)
        RowMenuItem(
          icon: TablerIcons.app_window,
          label: l10n.rowMenuOpenInNewWindow,
          onTap: window,
        ),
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
      if (a.onMoveToFolder case final move?)
        RowMenuItem(
          icon: TablerIcons.folder_symlink,
          label: l10n.setlistMoveToFolder,
          more: !wide,
          onTap: move,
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

  /// The amber Open.
  Widget _openButton(BuildContext context, VoidCallback open) => SizedBox(
    height: 44,
    child: Tap(
      onTap: open,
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
              context.l10n.rowMenuOpen,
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
  );
}
