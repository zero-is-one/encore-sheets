import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/pages/settings_controls.dart';
import 'score_marks.dart';

/// Side panel of the on-page buttons editor (Tools › Buttons): "+ Add
/// button" (then tap the page where it goes), the buttons on this page,
/// and the selected one's label, colour and action. Buttons can be dragged
/// on the page while the editor is open.
class ButtonsEditorPanel extends StatefulWidget {
  const ButtonsEditorPanel({
    required this.marks,
    required this.page,
    required this.placing,
    required this.selected,
    required this.onPlacing,
    required this.onSelect,
    required this.onDone,
    super.key,
  });

  final ScoreMarks marks;

  /// 0-based page being edited.
  final int page;
  final bool placing;
  final PageButton? selected;
  final ValueChanged<bool> onPlacing;
  final ValueChanged<PageButton?> onSelect;
  final VoidCallback onDone;

  @override
  State<ButtonsEditorPanel> createState() => _ButtonsEditorPanelState();
}

class _ButtonsEditorPanelState extends State<ButtonsEditorPanel> {
  final _label = TextEditingController();

  @override
  void didUpdateWidget(ButtonsEditorPanel old) {
    super.didUpdateWidget(old);
    if (!identical(old.selected, widget.selected)) {
      _label.text = widget.selected?.label ?? '';
    }
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _edit(VoidCallback change) {
    change();
    widget.marks.changed();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final buttons = widget.marks.buttons
        .where((b) => b.page == widget.page)
        .toList();
    final b = widget.selected;
    return FrostedPanel(
      width: 300,
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.marksButtonsTitle(widget.page + 1),
                    style: EncoreText.serif(size: 19),
                  ),
                ),
                AmberButton(
                  label: l10n.commonDone,
                  height: 34,
                  radius: 10,
                  fontSize: 13,
                  onTap: widget.onDone,
                ),
              ],
            ),
            const SizedBox(height: 12),
            widget.placing
                ? Text(
                    l10n.marksButtonsPlaceHint,
                    style: EncoreText.sans(size: 13, color: EncoreColors.amber),
                  )
                : SoftButton(
                    icon: TablerIcons.plus,
                    label: l10n.marksButtonsAdd,
                    height: 40,
                    radius: 12,
                    onTap: () => widget.onPlacing(true),
                  ),
            const SizedBox(height: 8),
            for (final x in buttons)
              Tap(
                onTap: () => widget.onSelect(x),
                radius: 10,
                color: identical(x, b)
                    ? EncoreColors.amber.withValues(alpha: 0.12)
                    : Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: x.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          x.label,
                          style: EncoreText.sans(size: 13.5),
                        ),
                      ),
                      Text(
                        x.action.label(l10n),
                        style: EncoreText.sans(
                          size: 11,
                          color: EncoreColors.white(0.45),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (b != null) ..._details(l10n, b),
          ],
        ),
      ),
    );
  }

  List<Widget> _details(AppLocalizations l10n, PageButton b) => [
    SettingsBlock(
      title: l10n.marksButtonLabel,
      child: TextField(
        controller: _label,
        style: EncoreText.sans(size: 14),
        onChanged: (v) => _edit(() => b.label = v),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: EncoreColors.white(0.06),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    ),
    SettingsBlock(
      title: l10n.marksButtonColour,
      child: Row(
        children: [
          for (final c in markColors)
            GestureDetector(
              onTap: () => setState(() => _edit(() => b.color = c)),
              child: Container(
                width: 26,
                height: 26,
                margin: const EdgeInsetsDirectional.only(end: 8),
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: c == b.color ? Colors.white : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
    SettingsBlock(
      title: l10n.marksButtonWhenTapped,
      child: ChoiceChips<ButtonAction>(
        options: ButtonAction.values,
        selected: b.action,
        label: (a) => a.label(l10n),
        onSelect: (a) => setState(() => _edit(() => b.action = a)),
      ),
    ),
    const SizedBox(height: 14),
    SoftButton(
      icon: TablerIcons.trash,
      label: l10n.marksButtonDelete,
      height: 38,
      radius: 10,
      fontSize: 13,
      onTap: () {
        _edit(() => widget.marks.buttons.remove(b));
        widget.onSelect(null);
      },
    ),
  ];
}
