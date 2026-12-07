import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/window_mode.dart';
import 'menu_page_preview.dart';

/// A score row's ⋯ menu in the Scores popover (also a long press on the
/// row): favorite or unfavorite the score, add it to a setlist (which
/// opens the setlist picker in its place), edit its metadata (which opens
/// the Metadata popup), open it in a new tab or window, or select it.
///
/// [wide], where there is room, puts the score's pages on the left
/// ([MenuPagePreview]) and an Open button under the items, which opens
/// the score on the page showing; New window opens on that page too.
/// Narrow, it is a plain list with a Preview item instead.
class ScoreRowMenu extends StatefulWidget {
  const ScoreRowMenu({
    required this.score,
    required this.favorite,
    required this.onFavorite,
    required this.onAddTo,
    required this.onEditMetadata,
    this.wide = false,
    this.onOpen,
    this.onPreview,
    this.onNewTab,
    this.onNewWindow,
    this.onSelect,
    super.key,
  });

  static const width = 240.0;

  /// Rough height, for placing it above its button near the bottom.
  static const height = 360.0;

  /// The [wide] menu's size.
  static const wideWidth = 540.0;
  static const wideHeight = 404.0;

  final Score score;
  final bool favorite;
  final bool wide;
  final VoidCallback onFavorite;
  final VoidCallback onAddTo;
  final VoidCallback onEditMetadata;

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

  /// Starts select mode with this score selected (from a long press).
  final VoidCallback? onSelect;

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
          children: [_title(), ..._items(preview: true)],
        ),
      );
    }
    final open = widget.onOpen!;
    return SizedBox(
      height: ScoreRowMenu.wideHeight,
      child: FrostedPanel(width: ScoreRowMenu.wideWidth, child: _wideRow(open)),
    );
  }

  Widget _wideRow(ValueChanged<int> open) => Row(
    spacing: 14,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        width: 236,
        child: MenuPagePreview(
          score: widget.score,
          page: _page,
          onPage: (p) => setState(() => _page = p),
          onOpen: () => open(_page),
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading(),
            ..._items(preview: false),
            const Spacer(),
            _OpenButton(
              label: context.l10n.browseOpenOnPage(_page + 1),
              onTap: () => open(_page),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _title() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
    child: Text(
      widget.score.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
    ),
  );

  /// The wide menu's title and composer, over the items.
  Widget _heading() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.score.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(size: 15, weight: FontWeight.w600),
        ),
        if (widget.score.composer.isNotEmpty)
          Text(
            widget.score.composer,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
          ),
      ],
    ),
  );

  List<Widget> _items({required bool preview}) {
    final l10n = context.l10n;
    final w = widget;
    // A score window only reads the library: Preview and New tab.
    final edits = !WindowMode.scoreWindow;
    return [
      if (edits) ...[
        _Item(
          icon: w.favorite ? TablerIcons.heart_off : TablerIcons.heart,
          color: EncoreColors.rose,
          label: w.favorite
              ? l10n.browseRemoveFromFavorites
              : l10n.browseAddToFavorites,
          onTap: w.onFavorite,
        ),
        _Item(
          icon: TablerIcons.playlist_add,
          label: l10n.setlistAddTo,
          onTap: w.onAddTo,
        ),
      ],
      if (w.onPreview case final p? when preview)
        _Item(icon: TablerIcons.eye, label: l10n.browsePreview, onTap: p),
      if (edits)
        _Item(
          icon: TablerIcons.pencil,
          label: l10n.browseEditMetadata,
          onTap: w.onEditMetadata,
        ),
      if (w.onNewTab case final open?)
        _Item(icon: TablerIcons.browser_plus, label: l10n.tabsNew, onTap: open),
      if (w.onNewWindow case final open?)
        _Item(
          icon: TablerIcons.app_window,
          label: l10n.scoreWindowOpen,
          onTap: () => open(preview ? null : _page),
        ),
      if (w.onSelect case final select? when edits)
        _Item(
          icon: TablerIcons.checkbox,
          label: l10n.browseSelect,
          onTap: select,
        ),
    ];
  }
}

class _OpenButton extends StatelessWidget {
  const _OpenButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Tap(
      onTap: onTap,
      radius: 10,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: EncoreColors.amber,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: 13.5,
              weight: FontWeight.w600,
              color: EncoreColors.ink,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            spacing: 12,
            children: [
              AppIcon(icon, size: 15, color: color ?? EncoreColors.white(0.8)),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
