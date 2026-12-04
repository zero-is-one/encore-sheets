import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'panel_parts.dart';
import 'score_marks.dart';

/// The Buttons tab: a tile for each action (tap it then the page, or drag
/// it there), and the buttons on the page showing (tap to select).
class ButtonsTab extends StatelessWidget {
  const ButtonsTab({required this.editor, required this.page, super.key});

  final ActionButtonsEditor editor;
  final int page;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final here = [
      for (final b in editor.marks.buttons)
        if (b.page == page) b,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelLabel(l10n.marksNewButton),
        TileGrid(
          children: [
            for (final a in ButtonAction.values)
              ActionTile(
                icon: a.icon,
                label: a.label(l10n),
                color: EncoreColors.sky,
                drop: ButtonTileDrop(a),
                on: editor.placing == Placing.button && editor.arming == a,
                onTap: () => editor.armButton(a),
              ),
          ],
        ),
        PanelLabel(l10n.marksButtonsOnPage(page + 1)),
        if (here.isEmpty)
          Text(
            l10n.marksNoButtons,
            style: EncoreText.sans(size: 13, color: EncoreColors.white(0.45)),
          ),
        for (final b in here) _row(l10n, b),
      ],
    );
  }

  Widget _row(AppLocalizations l10n, PageButton b) {
    final on = identical(editor.selectedButton, b);
    return Tap(
      onTap: () => editor.selectButton(on ? null : b),
      radius: 10,
      color: on ? EncoreColors.sky.withValues(alpha: 0.12) : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: b.color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                b.label.isEmpty ? b.action.label(l10n) : b.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: 13.5),
              ),
            ),
            Text(
              b.action.label(l10n),
              style: EncoreText.sans(size: 11, color: EncoreColors.white(0.45)),
            ),
          ],
        ),
      ),
    );
  }
}
