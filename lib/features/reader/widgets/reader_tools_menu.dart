import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/motion.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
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
/// tool under its group (This score, Perform, Practice, Library).
/// Long-press any row to pin or unpin it, or tap a row's amber pin to
/// unpin it. Annotate has no row: the top bar's pen opens it. While some
/// tools are out of sight below, [MoreToolsBelow] says so.
/// Sync status, Settings and
/// Support are pinned at the bottom. Tools locked by Restrictions show a
/// lock; opening one ([onTool]) asks for the passcode. It slides in from
/// the right edge.
class ReaderToolsMenu extends StatefulWidget {
  const ReaderToolsMenu({
    required this.onClose,
    required this.onTool,
    required this.onSettings,
    required this.onSupport,
    this.onSearch,
    this.onImport,
    super.key,
  });

  static const width = 280.0;

  final VoidCallback onClose;
  final ValueChanged<ReaderTool> onTool;
  final VoidCallback onSettings;
  final VoidCallback onSupport;

  /// Search and Import, given when the top bar is too narrow to show them
  /// (see `ReaderTopBar.folds`): rows at the top of the list.
  final VoidCallback? onSearch;
  final VoidCallback? onImport;

  @override
  State<ReaderToolsMenu> createState() => _ReaderToolsMenuState();
}

class _ReaderToolsMenuState extends State<ReaderToolsMenu> {
  /// A pinned tool is being dragged: the trash covers the tools below.
  bool _dragging = false;

  final _scroll = ScrollController();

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
                    child: PinnedToolsGrid(
                      pins: _pins,
                      onOpen: widget.onTool,
                      onDragging: (on) => setState(() => _dragging = on),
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
                // Backup and Settings belong to the main app, not a score
                // window.
                if (!WindowMode.scoreWindow)
                  SidebarFooter(
                    onSettings: widget.onSettings,
                    onSupport: widget.onSupport,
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
      const SizedBox(height: 12),
      Text(
        l10n.toolsPinHint,
        textAlign: TextAlign.center,
        style: EncoreText.sans(
          size: TextSize.caption,
          color: EncoreColors.textMuted,
        ),
      ),
    ];
  }

  static Widget get _lock =>
      AppIcon(TablerIcons.lock, size: 12, color: EncoreColors.textMuted);

  Widget _row(AppLocalizations l10n, ReaderTool t) => SidebarNavItem(
    icon: t.icon,
    label: t.label(l10n),
    count: '',
    onTap: () => widget.onTool(t),
    onLongPress: () => togglePin(t),
    trailing: t.locked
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

  /// "Tools" title, a lock while Restrictions are on, and the close button.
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
