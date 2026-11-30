import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/sidebar_parts.dart';
import '../../present/presenter.dart';
import '../browse/popover_controls.dart';
import '../settings/app_prefs.dart';
import 'reader_tools.dart';
import 'tool_hero_card.dart';

export 'reader_tools.dart';

/// Side menu from the toolbar's "…" button, in the sidebar style. A search
/// field filters every tool. Without a search, pinned tools sit as a row
/// of icon buttons at the top (long-press any row to pin or unpin it),
/// then Annotate and Display as large cards, then every other tool under
/// its group (This score, Practice, Library). Sync status, Settings and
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
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) =>
          FractionalTranslation(translation: Offset(t, 0), child: child),
      child: Container(
        width: ReaderToolsMenu.width,
        decoration: BoxDecoration(
          color: EncoreColors.ink,
          border: Border(left: BorderSide(color: EncoreColors.white(0.1))),
          boxShadow: const [
            BoxShadow(color: Color(0x66000000), blurRadius: 40),
          ],
        ),
        child: SafeArea(
          left: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              pinnedTools,
              Restrictions.shared,
              Presenter.shared,
            ]),
            builder: (context, _) => Column(
              children: [
                _header(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: PopoverSearchField(
                    hint: 'Find a tool',
                    onSearch: (q) => setState(() => _query = q),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    children: _query.isEmpty ? _browse() : _results(),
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

  /// Pinned tools, hero cards, then each group of tools under its label.
  List<Widget> _browse() {
    final pins = pinnedTools.value;
    final heroes = [ReaderTool.annotate, ReaderTool.display];
    return [
      if (pins.isNotEmpty) ...[
        const SidebarSectionLabel('Pinned'),
        Wrap(spacing: 6, runSpacing: 6, children: pins.map(_pin).toList()),
        const SizedBox(height: 16),
      ],
      Row(
        children: [
          for (final (i, t) in heroes.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onLongPress: () => togglePin(t),
                child: ToolHeroCard(
                  icon: t.locked ? TablerIcons.lock : t.icon,
                  label: t.label,
                  onTap: () => _open(t),
                ),
              ),
            ),
          ],
        ],
      ),
      for (final group in ReaderTool.groups) ...[
        const SizedBox(height: 20),
        SidebarSectionLabel(group),
        ...ReaderTool.values.where((t) => t.group == group).map(_row),
      ],
      const SizedBox(height: 12),
      Text(
        'Hold a tool to pin it to the top.',
        textAlign: TextAlign.center,
        style: EncoreText.sans(size: 11.5, color: EncoreColors.white(0.35)),
      ),
    ];
  }

  /// Every tool whose name contains the search, in one flat list.
  List<Widget> _results() {
    final q = _query.toLowerCase();
    final matches = ReaderTool.values
        .where((t) => t.label.toLowerCase().contains(q))
        .toList();
    if (matches.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            'No tools match "$_query"',
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: 13, color: EncoreColors.white(0.45)),
          ),
        ),
      ];
    }
    return matches.map(_row).toList();
  }

  Widget _row(ReaderTool t) => SidebarNavItem(
    icon: t.icon,
    label: t.label,
    count: '',
    onTap: () => _open(t),
    onLongPress: () => togglePin(t),
    trailing: t.locked
        ? AppIcon(TablerIcons.lock, size: 12, color: EncoreColors.white(0.45))
        : t == ReaderTool.present && Presenter.shared.on
        ? Text(
            'On',
            style: EncoreText.sans(
              size: 11.5,
              weight: FontWeight.w600,
              color: EncoreColors.amber,
            ),
          )
        : pinnedTools.value.contains(t)
        ? const AppIcon(TablerIcons.pin, size: 12, color: EncoreColors.amber)
        : null,
  );

  /// A pinned tool: an icon button; long-press unpins it.
  Widget _pin(ReaderTool t) => Tooltip(
    message: t.label,
    child: SizedBox.square(
      dimension: 44,
      child: Tap(
        onTap: () => _open(t),
        onLongPress: () => togglePin(t),
        radius: 10,
        color: EncoreColors.white(0.07),
        child: Center(
          child: AppIcon(
            t.locked ? TablerIcons.lock : t.icon,
            size: 16,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );

  /// "Tools" title, a lock while Restrictions are on, and the close button.
  Widget _header() => Container(
    height: 72,
    padding: const EdgeInsets.only(left: 24, right: 12),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
    ),
    child: Row(
      children: [
        Text('Tools', style: EncoreText.serif(size: 22)),
        if (Restrictions.shared.any) ...[
          const SizedBox(width: 10),
          Tooltip(
            message: 'Restrictions are on',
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
