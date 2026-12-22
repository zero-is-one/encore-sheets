import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/motion.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../../core/widgets/sidebar_parts.dart';
import '../../../core/window_mode.dart';
import '../../backup/widgets/backup_sidebar_status.dart';
import '../../face/face_settings.dart';
import '../../face/ui/face_on_dot.dart';
import '../../present/presenter.dart';
import '../settings/app_prefs.dart';
import 'more_tools_below.dart';
import 'pinned_tools_grid.dart';
import 'reader_tools.dart';

export 'reader_tools.dart';

/// Side menu from the toolbar's "…" button, in the sidebar style. Pinned
/// tools stay at the top in a [PinnedToolsGrid] (hold one to drag it to a
/// new place, or down onto the tools below, which turn into one big
/// [PinTrash] while a pin is dragged, to unpin it). Below the pins, every
/// tool under its group (This score, Perform, Practice, Library), then
/// Settings under App. Long-press any row to pin or unpin it, or tap a
/// row's amber pin to unpin it. Edit pins (the header's grid with a plus)
/// makes that visible: each row gets a pin to tap, each pin a ✕ and a grip,
/// and Done ends it. Annotate has no row: the top bar's pen opens it. While
/// some tools are out of sight below, [MoreToolsBelow] says so. How backups
/// stand is pinned at the bottom. Tools locked by Restrictions show a lock;
/// opening one ([onTool]) asks for the passcode. It slides in from the
/// right edge.
class ReaderToolsMenu extends StatefulWidget {
  const ReaderToolsMenu({
    required this.onClose,
    required this.onTool,
    required this.onSettings,
    this.onSearch,
    this.onImport,
    super.key,
  });

  static const width = 280.0;

  final VoidCallback onClose;
  final ValueChanged<ReaderTool> onTool;
  final VoidCallback onSettings;

  /// Search and Import, given when the top bar is too narrow to show them
  /// (see `ReaderTopBar.folds`): rows at the top of the list.
  final VoidCallback? onSearch;
  final VoidCallback? onImport;

  @override
  State<ReaderToolsMenu> createState() => _ReaderToolsMenuState();
}

class _ReaderToolsMenuState extends State<ReaderToolsMenu> with ReopenAware {
  /// A pinned tool is being dragged: the trash covers the tools below.
  bool _dragging = false;

  /// Edit pins is on: rows pin and unpin rather than open.
  bool _editing = false;

  final _scroll = ScrollController();

  /// Opens on the tools again, however it was left.
  @override
  void reopened() => _editing = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The pinned tools offered here ([ReaderTool.available]).
  List<ReaderTool> get _pins => [
    for (final t in pinnedTools.value)
      if (t.available) t,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // It sits at the end edge: the right, or the left in right-to-left
    // languages.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: motion(context, const Duration(milliseconds: 220)),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => FractionalTranslation(
        translation: Offset(rtl ? -t : t, 0),
        child: child,
      ),
      child: Container(
        width: ReaderToolsMenu.width,
        decoration: BoxDecoration(
          color: EncoreColors.ink,
          border: BorderDirectional(
            start: BorderSide(color: EncoreColors.border),
          ),
          boxShadow: const [
            BoxShadow(color: EncoreColors.scrimLight, blurRadius: 40),
          ],
        ),
        child: SafeArea(
          left: rtl,
          right: !rtl,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              pinnedTools,
              Restrictions.shared,
              Presenter.shared,
              FaceSettings.shared,
            ]),
            builder: (context, _) => Column(
              children: [
                _header(l10n),
                if (_pins.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    // Many of them in a short window scroll, so the list
                    // keeps some room.
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.max(
                          2 * PinnedToolsGrid.tileHeight,
                          MediaQuery.sizeOf(context).height - 320,
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: PinnedToolsGrid(
                          pins: _pins,
                          onOpen: widget.onTool,
                          onDragging: (on) => setState(() => _dragging = on),
                          editing: _editing,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  // While a pin is dragged the whole list below the pins
                  // is one big trash: drop there to unpin.
                  child: Stack(
                    children: [
                      MoreToolsBelow(
                        controller: _scroll,
                        child: ListView(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                          children: _browse(l10n),
                        ),
                      ),
                      if (_dragging)
                        const Positioned.fill(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(12, 12, 12, 16),
                            child: PinTrash(),
                          ),
                        ),
                    ],
                  ),
                ),
                // Backup belongs to the main app, not a score window.
                if (!WindowMode.scoreWindow)
                  SidebarFooter(
                    backup: BackupSidebarStatus(
                      locked: ReaderTool.backup.locked,
                      onTap: () => widget.onTool(ReaderTool.backup),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// This score's tools first, then each other group of tools under its
  /// label.
  List<Widget> _browse(AppLocalizations l10n) {
    List<Widget> group(ReaderToolGroup g) => [
      SidebarSectionLabel(g.label(l10n)),
      for (final t in ReaderTool.values)
        if (t.group == g && t.available) _row(l10n, t),
    ];
    bool offered(ReaderToolGroup g) =>
        ReaderTool.values.any((t) => t.group == g && t.available);
    final folded = [
      if (widget.onSearch case final onSearch?)
        SidebarNavItem(
          icon: TablerIcons.search,
          label: l10n.commonSearch,
          count: '',
          onTap: onSearch,
        ),
      if (widget.onImport case final onImport?)
        SidebarNavItem(
          icon: TablerIcons.music_plus,
          label: l10n.browseImport,
          count: '',
          onTap: onImport,
          trailing: Restrictions.shared.locksTool(LockedTool.import)
              ? _lock
              : null,
        ),
    ];
    return [
      if (folded.isNotEmpty) ...[...folded, const SizedBox(height: 20)],
      ...group(ReaderToolGroup.thisScore),
      for (final g in ReaderToolGroup.values)
        if (g != ReaderToolGroup.thisScore && offered(g)) ...[
          const SizedBox(height: 20),
          ...group(g),
        ],
      // Settings belongs to the main app, not a score window; it can't be
      // pinned.
      if (!WindowMode.scoreWindow) ...[
        const SizedBox(height: 20),
        SidebarSectionLabel(l10n.toolsGroupApp),
        SidebarNavItem(
          icon: TablerIcons.settings,
          label: l10n.coreSidebarSettings,
          count: '',
          onTap: _editing ? () {} : widget.onSettings,
        ),
      ],
    ];
  }

  static Widget get _lock =>
      AppIcon(TablerIcons.lock, size: 12, color: EncoreColors.textMuted);

  Widget _row(AppLocalizations l10n, ReaderTool t) => SidebarNavItem(
    icon: t.icon,
    label: t.label(l10n),
    count: '',
    // Editing pins: the whole row pins or unpins it.
    onTap: _editing ? () => togglePin(t) : () => widget.onTool(t),
    onLongPress: () => togglePin(t),
    trailing: _editing
        ? _pinToggle(l10n, t)
        : t.locked
        ? _lock
        : t == ReaderTool.faceGestures && FaceSettings.shared.on
        ? const FaceOnDot()
        : t == ReaderTool.present && Presenter.shared.on
        ? Text(
            l10n.commonOn,
            style: EncoreText.sans(
              size: TextSize.caption,
              weight: FontWeight.w600,
              color: EncoreColors.amber,
            ),
          )
        : pinnedTools.value.contains(t)
        ? GestureDetector(
            // Tapping the pin unpins the tool; the rest of the row opens it.
            behavior: HitTestBehavior.opaque,
            onTap: () => togglePin(t),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: AppIcon(
                TablerIcons.pin,
                size: 12,
                color: EncoreColors.amber,
              ),
            ),
          )
        : null,
  );

  /// Editing pins: the pin at the end of [t]'s row, amber and filled when
  /// pinned. Tapping it pins or unpins the tool, as the row does.
  Widget _pinToggle(AppLocalizations l10n, ReaderTool t) {
    final on = pinnedTools.value.contains(t);
    final name = t.label(l10n);
    return Semantics(
      label: on ? l10n.toolsUnpinTool(name) : l10n.toolsPin(name),
      button: true,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8, end: 2),
        child: AppIcon(
          on ? TablerIcons.pin_filled : TablerIcons.pin,
          size: 14,
          color: on ? EncoreColors.amber : EncoreColors.iconFaint,
        ),
      ),
    );
  }

  /// "Tools" title, a lock while Restrictions are on, Edit pins (Done while
  /// editing), and the close button.
  Widget _header(AppLocalizations l10n) => Container(
    height: 72,
    padding: const EdgeInsetsDirectional.only(start: 24, end: 12),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: Row(
      children: [
        Text(l10n.toolsTitle, style: EncoreText.serif(size: TextSize.headline)),
        if (Restrictions.shared.any) ...[
          const SizedBox(width: 10),
          Tooltip(
            message: l10n.toolsRestrictionsOn,
            child: AppIcon(
              TablerIcons.lock,
              size: 14,
              color: EncoreColors.textMuted,
            ),
          ),
        ],
        const Spacer(),
        if (_editing)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: AmberButton(
              label: l10n.commonDone,
              height: 32,
              radius: 8,
              horizontal: 12,
              onTap: () => setState(() => _editing = false),
            ),
          )
        else
          SizedBox.square(
            dimension: 40,
            child: Tap(
              onTap: () => setState(() => _editing = true),
              radius: 8,
              tooltip: l10n.toolsEditPins,
              child: Center(
                child: AppIcon(
                  TablerIcons.layout_grid_add,
                  size: 16,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ),
          ),
        SizedBox.square(
          dimension: 40,
          child: Tap(
            onTap: widget.onClose,
            radius: 8,
            child: Center(
              child: AppIcon(
                TablerIcons.x,
                size: 16,
                color: EncoreColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
