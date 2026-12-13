import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'action_picker.dart';
import 'button_details.dart';
import 'link_details.dart';
import 'panel_parts.dart';

/// The one card every selected mark gets, jump or button alike: its name
/// and a close button, When tapped (what it does, with Change to pick
/// anything else, a jump or an action), then its own settings.
class MarkCard extends StatefulWidget {
  const MarkCard({
    required this.editor,
    required this.onChange,
    required this.onApplySize,
    this.inSetlist = false,
    super.key,
  });

  final ActionButtonsEditor editor;

  /// A new choice from Change (the reader says when it finished a jump).
  final ValueChanged<MarkChoice> onChange;
  final void Function(double size, SizeScope scope) onApplySize;
  final bool inSetlist;

  @override
  State<MarkCard> createState() => _MarkCardState();
}

class _MarkCardState extends State<MarkCard> {
  /// Change is open: the picker shows under When tapped.
  bool _picking = false;

  ActionButtonsEditor get _e => widget.editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final link = _e.selectedLink;
    final button = _e.selectedButton;
    final IconData icon;
    final String does;
    final String? where;
    final String name;
    final MarkChoice? current;
    final Color color;
    if (link != null) {
      final tile = LinkTile.named(link.label, l10n);
      icon = (tile ?? LinkTile.anywhere).icon;
      does = (tile ?? LinkTile.anywhere).label(l10n);
      where = l10n.marksLinkRouteLong(link.from + 1, link.to + 1);
      name = link.label.isEmpty ? l10n.marksLinkNameAnywhere : link.label;
      current = tile == null ? null : JumpChoice(tile);
      color = link.color;
    } else if (button != null) {
      icon = button.action.icon;
      does = button.action.label(l10n);
      where = null;
      name = button.label.isEmpty ? does : button.label;
      current = ActionChoice(button.action);
      color = button.color;
    } else {
      return const SizedBox.shrink();
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.serif(size: TextSize.title),
              ),
            ),
            RoundIconButton(
              icon: TablerIcons.x,
              tooltip: l10n.commonClose,
              size: 36,
              iconSize: 14,
              background: EncoreColors.fillRaised,
              onTap: _e.close,
            ),
          ],
        ),
        PanelLabel(l10n.marksButtonWhenTapped),
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 6, 8),
          decoration: BoxDecoration(
            color: EncoreColors.fill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              AppIcon(icon, size: 18, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      does,
                      style: EncoreText.sans(
                        size: TextSize.callout,
                        weight: FontWeight.w600,
                      ),
                    ),
                    if (where != null)
                      Text(
                        where,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
              SoftButton(
                label: _picking ? l10n.commonClose : l10n.marksChange,
                height: 36,
                radius: 10,
                fontSize: 13,
                horizontal: 12,
                bordered: false,
                onTap: () => setState(() => _picking = !_picking),
              ),
            ],
          ),
        ),
        if (_picking)
          ActionPicker(
            selected: current,
            onPick: (c) {
              setState(() => _picking = false);
              widget.onChange(c);
            },
          ),
        if (link != null)
          LinkDetails(
            key: ObjectKey(link),
            editor: _e,
            link: link,
            inSetlist: widget.inSetlist,
            onApplySize: widget.onApplySize,
          )
        else if (button != null)
          ButtonDetails(
            // A new action starts its setting afresh (and its undo step).
            key: ValueKey((button, button.action)),
            editor: _e,
            button: button,
          ),
      ],
    );
  }
}
