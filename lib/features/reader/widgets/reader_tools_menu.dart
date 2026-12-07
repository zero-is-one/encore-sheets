import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/sidebar_parts.dart';
import '../../../core/window_mode.dart';
import '../../present/presenter.dart';
import '../browse/popover_controls.dart';
import '../settings/app_prefs.dart';
import 'pinned_tools_grid.dart';
import 'reader_tools.dart';

export 'reader_tools.dart';

/// Side menu from the toolbar's "…" button, in the sidebar style. Pinned
/// tools stay at the top in a [PinnedToolsGrid] (hold one to drag it to a
/// new place, or onto the trash that covers the search meanwhile to unpin
/// it), above a search field that filters every tool. Long-press any row
/// to pin or unpin it, or tap a row's amber pin to unpin it. Without a
/// search, This score's tools come first, then every other tool under
/// its group (View & share, Practice, Library). Annotate
/// has no row: the top bar's pen opens it, and a search still finds it.
/// Sync status, Settings and
/// Support are pinned at the bottom. Tools locked by Restrictions show a
/// lock and call [onLocked] instead. It slides in from the right edge.
class ReaderToolsMenu extends StatefulWidget {
  const ReaderToolsMenu({
    required this.onClose,
    required this.onTool,
    required this.onSettings,
    required this.onSupport,
    this.onLocked,
    super.key,
  });

  static const width = 280.0;

  final VoidCallback onClose;
  final ValueChanged<ReaderTool> onTool;
  final VoidCallback onSettings;
  final VoidCallback onSupport;
  final ValueChanged<ReaderTool>? onLocked;

  @override
  State<ReaderToolsMenu> createState() => _ReaderToolsMenuState();
}

class _ReaderToolsMenuState extends State<ReaderToolsMenu> {
  String _query = '';

  /// A pinned tool is being dragged: the trash shows over the search.
  bool _dragging = false;

  void _open(ReaderTool t) =>
      t.locked ? widget.onLocked?.call(t) : widget.onTool(t);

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
      duration: const Duration(milliseconds: 220),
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
            start: BorderSide(color: EncoreColors.white(0.1)),
          ),
          boxShadow: const [
            BoxShadow(color: Color(0x66000000), blurRadius: 40),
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
            ]),
            builder: (context, _) => Column(
              children: [
                _header(l10n),
                if (_pins.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: PinnedToolsGrid(
                      pins: _pins,
                      onOpen: _open,
                      onDragging: (on) => setState(() => _dragging = on),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  // The trash covers the search while a pin is dragged;
                  // the search stays underneath so its text is kept.
                  child: Stack(
                    children: [
                      PopoverSearchField(
                        hint: l10n.toolsSearchHint,
                        onSearch: (q) => setState(() => _query = q),
                      ),
                      if (_dragging) const Positioned.fill(child: PinTrash()),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    children: _query.isEmpty ? _browse(l10n) : _results(l10n),
                  ),
                ),
                // Backup and Settings belong to the main app, not a score
                // window.
                if (!WindowMode.scoreWindow)
                  SidebarFooter(
                    onSettings: widget.onSettings,
                    onSupport: widget.onSupport,
                    onBackup: () => _open(ReaderTool.backup),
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
    return [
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
        style: EncoreText.sans(size: 11.5, color: EncoreColors.white(0.35)),
      ),
    ];
  }

  /// Every tool whose name contains the search, in one flat list.
  List<Widget> _results(AppLocalizations l10n) {
    final matches = ReaderTool.values
        .where((t) => t.available && toolMatches(t, _query, l10n))
        .toList();
    if (matches.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            l10n.toolsNoMatch(_query),
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: 13, color: EncoreColors.white(0.45)),
          ),
        ),
      ];
    }
    return [for (final t in matches) _row(l10n, t)];
  }

  Widget _row(AppLocalizations l10n, ReaderTool t) => SidebarNavItem(
    icon: t.icon,
    label: t.label(l10n),
    count: '',
    onTap: () => _open(t),
    onLongPress: () => togglePin(t),
    trailing: t.locked
        ? AppIcon(TablerIcons.lock, size: 12, color: EncoreColors.white(0.45))
        : t == ReaderTool.present && Presenter.shared.on
        ? Text(
            l10n.commonOn,
            style: EncoreText.sans(
              size: 11.5,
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
      border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
    ),
    child: Row(
      children: [
        Text(l10n.toolsTitle, style: EncoreText.serif(size: 22)),
        if (Restrictions.shared.any) ...[
          const SizedBox(width: 10),
          Tooltip(
            message: l10n.toolsRestrictionsOn,
            child: AppIcon(
              TablerIcons.lock,
              size: 14,
              color: EncoreColors.white(0.5),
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
                color: EncoreColors.white(0.7),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
