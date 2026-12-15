import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'reader_action_groups.dart';

/// A group's line in an `ActionMenu`, and its [items] under it while open.
class ActionMenuGroup extends PopupMenuEntry<int> {
  const ActionMenuGroup({
    required this.group,
    required this.picked,
    required this.items,
    super.key,
  });

  final ReaderActionGroup group;

  /// The menu's value is one of [items]: the group starts open.
  final bool picked;
  final List<PopupMenuItem<int>> items;

  @override
  double get height => 40;

  @override
  bool represents(int? value) => items.any((i) => i.represents(value));

  @override
  State<ActionMenuGroup> createState() => _ActionMenuGroupState();
}

class _ActionMenuGroupState extends State<ActionMenuGroup> {
  late bool _open = widget.picked;

  void _toggle() {
    setState(() => _open = !_open);
    if (!_open) return;
    // Near the end of the menu the choices would open out of sight.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 150),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.picked ? EncoreColors.amber : Colors.white;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: _open,
          child: _Header(
            onToggle: _toggle,
            child: Row(
              children: [
                AppIcon(widget.group.icon, size: 16, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.group.label(context.l10n),
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                AppIcon(
                  _open ? TablerIcons.chevron_down : TablerIcons.chevron_right,
                  size: 12,
                  color: EncoreColors.textMuted,
                  directional: !_open,
                ),
              ],
            ),
          ),
        ),
        if (_open) ...widget.items,
      ],
    );
  }
}

/// A menu item that opens its group instead of closing the menu.
class _Header extends PopupMenuItem<int> {
  const _Header({required this.onToggle, required super.child})
    : super(height: 40);

  final VoidCallback onToggle;

  @override
  PopupMenuItemState<int, _Header> createState() => _HeaderState();
}

class _HeaderState extends PopupMenuItemState<int, _Header> {
  @override
  void handleTap() => widget.onToggle();
}
