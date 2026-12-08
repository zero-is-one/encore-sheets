import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/pages/settings_controls.dart';
import 'action_buttons_editor.dart';
import 'button_value_field.dart';
import 'panel_parts.dart';
import 'score_marks.dart';

/// The selected button's settings: label, what it does and that action's
/// setting, colour, size and Delete. Drag the button on the page to move
/// it.
class ButtonDetails extends StatefulWidget {
  const ButtonDetails({required this.editor, required this.button, super.key});

  final ActionButtonsEditor editor;
  final PageButton button;

  @override
  State<ButtonDetails> createState() => _ButtonDetailsState();
}

class _ButtonDetailsState extends State<ButtonDetails> {
  /// Typing is one step to undo.
  bool _labelled = false;
  bool _valued = false;

  /// The group whose actions show, once another is picked.
  ActionGroup? _group;

  ActionButtonsEditor get _e => widget.editor;
  PageButton get _b => widget.button;

  void _edit(VoidCallback change) {
    _e.record();
    change();
    _e.changed();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: EncoreColors.sky.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.sky.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelLabel(l10n.marksButtonLabel),
          PanelField(
            value: _b.label,
            hint: _b.action.label(l10n),
            onChanged: (v) {
              if (!_labelled) _e.record();
              _labelled = true;
              _b.label = v;
              _e.changed();
            },
          ),
          PanelLabel(l10n.marksButtonWhenTapped),
          // The group first, then that group's actions: not 21 at once.
          ChoiceChips<ActionGroup>(
            options: ActionGroup.values,
            selected: _group ?? ActionGroup.of(_b.action),
            label: (g) => g.label(l10n),
            onSelect: (g) => setState(() => _group = g),
          ),
          const SizedBox(height: 10),
          ChoiceChips<ButtonAction>(
            options: (_group ?? ActionGroup.of(_b.action)).actions,
            selected: _b.action,
            label: (a) => a.label(l10n),
            onSelect: (a) => _edit(() {
              _b.action = a;
              _valued = false;
            }),
          ),
          if (_b.action.value != ActionValue.none) ...[
            PanelLabel(l10n.marksButtonSetting),
            ButtonValueField(
              key: ValueKey(_b.action),
              button: _b,
              onChanged: (change) {
                if (!_valued) _e.record();
                _valued = true;
                change();
                _e.changed();
              },
              onRecordedChange: _edit,
            ),
          ],
          PanelLabel(l10n.marksButtonColour),
          Swatches(
            colors: markColors,
            selected: _b.color,
            onSelect: (c) => _edit(() => _b.color = c),
          ),
          PanelLabel(l10n.marksButtonSize),
          ChoiceChips<ButtonSize>(
            options: ButtonSize.values,
            selected: _b.size,
            label: (s) => s.label(l10n),
            onSelect: (s) => _edit(() => _b.size = s),
          ),
          const SizedBox(height: 14),
          SoftButton(
            icon: TablerIcons.trash,
            label: l10n.marksButtonDelete,
            height: 36,
            radius: 10,
            fontSize: 13,
            onTap: () => _e.deleteButton(_b),
          ),
        ],
      ),
    );
  }
}
