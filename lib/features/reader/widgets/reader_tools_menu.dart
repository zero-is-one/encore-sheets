import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/sidebar_parts.dart';
import '../browse/popover_controls.dart';
import 'tool_hero_card.dart';

/// One entry in the Tools menu. Items without an action aren't built yet.
typedef _Tool = (IconData icon, String label, VoidCallback? onTap);

/// Side menu from the toolbar's "…" button, in the sidebar style. A search
/// field filters every tool. Without a search, Annotate and Display sit as
/// large cards at the top, the other tools for this score are listed below,
/// and app-wide tools fold under "More tools". Sync status, Settings and
/// Support are pinned at the bottom (adding scores lives in the Scores
/// popover's Import menu). It slides in from the right edge.
class ReaderToolsMenu extends StatefulWidget {
  const ReaderToolsMenu({
    required this.onClose,
    required this.onAnnotate,
    required this.onDisplay,
    required this.onSettings,
    required this.onSupport,
    super.key,
  });

  static const width = 280.0;

  final VoidCallback onClose;
  final VoidCallback onAnnotate;
  final VoidCallback onDisplay;
  final VoidCallback onSettings;
  final VoidCallback onSupport;

  @override
  State<ReaderToolsMenu> createState() => _ReaderToolsMenuState();
}

class _ReaderToolsMenuState extends State<ReaderToolsMenu> {
  String _query = '';
  bool _moreOpen = false;

  static const List<_Tool> _scoreTools = [
    (TablerIcons.link, 'Links', null),
    (TablerIcons.hand_finger, 'Buttons', null),
    (TablerIcons.stack_2, 'Rearrange', null),
    (TablerIcons.crop, 'Crop', null),
    (TablerIcons.share, 'Share', null),
  ];

  static const List<_Tool> _moreTools = [
    (TablerIcons.piano, 'Piano', null),
    (TablerIcons.microphone, 'Record', null),
    (TablerIcons.player_play, 'Cue', null),
    (TablerIcons.gauge, 'Dashboard', null),
    (TablerIcons.history, 'Backup', null),
  ];

  List<_Tool> get _heroTools => [
    (TablerIcons.brush, 'Annotate', widget.onAnnotate),
    (TablerIcons.adjustments_horizontal, 'Display', widget.onDisplay),
  ];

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
          child: Column(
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Hero cards, this score's other tools, then the folding More section.
  List<Widget> _browse() => [
    Row(
      children: [
        for (final (i, (icon, label, onTap)) in _heroTools.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: ToolHeroCard(
              icon: icon,
              label: label,
              accent: i == 0,
              onTap: onTap!,
            ),
          ),
        ],
      ],
    ),
    const SizedBox(height: 12),
    ..._scoreTools.map(_row),
    const SizedBox(height: 8),
    SidebarNavItem(
      icon: _moreOpen ? TablerIcons.chevron_up : TablerIcons.chevron_down,
      label: _moreOpen ? 'Fewer tools' : 'More tools',
      count: _moreOpen ? '' : '${_moreTools.length}',
      onTap: () => setState(() => _moreOpen = !_moreOpen),
    ),
    if (_moreOpen) ..._moreTools.map(_row),
  ];

  /// Every tool whose name contains the search, in one flat list.
  List<Widget> _results() {
    final q = _query.toLowerCase();
    final matches = [
      ..._heroTools,
      ..._scoreTools,
      ..._moreTools,
    ].where((t) => t.$2.toLowerCase().contains(q)).toList();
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

  Widget _row(_Tool t) => SidebarNavItem(
    icon: t.$1,
    label: t.$2,
    count: '',
    onTap: t.$3 ?? () {},
  );

  /// "Tools" title and close button, 72 high like the sidebar's brand row.
  Widget _header() => Container(
    height: 72,
    padding: const EdgeInsets.only(left: 24, right: 12),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
    ),
    child: Row(
      children: [
        Expanded(child: Text('Tools', style: EncoreText.serif(size: 22))),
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
