import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/sidebar_parts.dart';
import '../../present/presenter.dart';
import '../browse/popover_controls.dart';
import '../settings/app_prefs.dart';
import 'reader_tools.dart';

export 'reader_tools.dart';

/// Side menu from the toolbar's "…" button, in the sidebar style. Pinned
/// tools, each an icon over its name in rows of three, stay at the top, above
/// a search field that filters every tool (long-press any row to pin or
/// unpin it, or tap a row's amber pin to unpin it). Without a search, This score's tools come first, then every
/// other tool under its group (View & share, Practice, Library). Annotate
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

  void _open(ReaderTool t) =>
      t.locked ? widget.onLocked?.call(t) : widget.onTool(t);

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
                _pinned(l10n),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: PopoverSearchField(
                    hint: l10n.toolsSearchHint,
                    onSearch: (q) => setState(() => _query = q),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    children: _query.isEmpty ? _browse(l10n) : _results(l10n),
                  ),
                ),
                SidebarFooter(
                  onSettings: widget.onSettings,
                  onSupport: widget.onSupport,
                  onSync: () => _open(ReaderTool.sync),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The pinned tools above the search, in rows of three equal slots (the
  /// last row's empty ones left blank); nothing at all while none are
  /// pinned. Past three rows the pins scroll, so the tool list keeps room.
  Widget _pinned(AppLocalizations l10n) {
    final pins = pinnedTools.value;
    if (pins.isEmpty) return const SizedBox.shrink();
    const gap = 6.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: _pinHeight * 3 + gap * 2),
        child: SingleChildScrollView(
          child: Column(
            spacing: gap,
            children: [
              for (var r = 0; r < pins.length; r += pinnedToolsPerRow)
                Row(
                  spacing: gap,
                  children: [
                    for (var i = r; i < r + pinnedToolsPerRow; i++)
                      Expanded(
                        child: i < pins.length
                            ? _pin(l10n, pins[i])
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  static const _pinHeight = 60.0;

  /// This score's tools first, then each other group of tools under its
  /// label.
  List<Widget> _browse(AppLocalizations l10n) {
    List<Widget> group(ReaderToolGroup g) => [
      SidebarSectionLabel(g.label(l10n)),
      for (final t in ReaderTool.values)
        if (t.group == g) _row(l10n, t),
    ];
    return [
      ...group(ReaderToolGroup.thisScore),
      for (final g in ReaderToolGroup.values)
        if (g != ReaderToolGroup.thisScore) ...[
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
    final q = _query.toLowerCase();
    final matches = ReaderTool.values
        .where((t) => t.label(l10n).toLowerCase().contains(q))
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

  /// A pinned tool: its icon with its name under it; long-press unpins it.
  Widget _pin(AppLocalizations l10n, ReaderTool t) => SizedBox(
    height: _pinHeight,
    child: Tap(
      onTap: () => _open(t),
      onLongPress: () => togglePin(t),
      radius: 10,
      color: EncoreColors.white(0.07),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(
              t.locked ? TablerIcons.lock : t.icon,
              size: 18,
              color: Colors.white,
            ),
            const SizedBox(height: 6),
            Text(
              t.label(l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: EncoreText.sans(size: 11, color: EncoreColors.white(0.8)),
            ),
          ],
        ),
      ),
    ),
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
