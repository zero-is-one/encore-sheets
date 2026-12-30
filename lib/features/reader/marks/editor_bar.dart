import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'link_navigation.dart';
import 'marks_list.dart';
import 'pedal_page.dart';

/// The Buttons editor's bar across the top: what to do (tap the music
/// where a button goes, tap a button to change it), everything in the
/// score (All), the pedal and looks (⋯), Undo and Done. Each of All and ⋯
/// opens its drawer under the bar. On a phone held upright what to do has a
/// line of its own over the buttons.
class EditorBar extends StatelessWidget {
  const EditorBar({
    required this.editor,
    required this.page,
    required this.run,
    required this.onGoTo,
    required this.onDone,
    super.key,
  });

  final ActionButtonsEditor editor;

  /// 0-based page showing.
  final int page;
  final LinkRun run;
  final ValueChanged<int> onGoTo;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final e = editor;
    final count = e.marks.links.length + e.marks.buttons.length;
    RoundIconButton round(IconData icon, String tip, VoidCallback? onTap) =>
        RoundIconButton(
          icon: icon,
          tooltip: tip,
          size: 40,
          iconSize: 15,
          background: EncoreColors.fillRaised,
          onTap: onTap,
        );
    final upright = PhoneScreen.upright(context);
    final hint = Row(
      children: [
        const AppIcon(
          TablerIcons.hand_finger,
          size: 18,
          color: EncoreColors.amber,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            l10n.marksEditorHint,
            maxLines: PhoneScreen.either(context) ? null : 2,
            overflow: PhoneScreen.either(context)
                ? null
                : TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textSecondary,
            ),
          ),
        ),
      ],
    );
    final all = SoftButton(
      icon: TablerIcons.list,
      label: l10n.marksAll(count),
      height: 40,
      radius: 12,
      fontSize: 13,
      horizontal: 12,
      active: e.drawer == EditorDrawer.list,
      onTap: () => e.toggleDrawer(EditorDrawer.list),
    );
    final buttons = [
      round(
        TablerIcons.dots,
        l10n.marksPedalTitle,
        () => e.toggleDrawer(EditorDrawer.pedal),
      ),
      const SizedBox(width: 6),
      round(
        TablerIcons.arrow_back_up,
        l10n.commonUndo,
        e.canUndo ? e.undo : null,
      ),
      const SizedBox(width: 6),
      AmberButton(
        label: l10n.commonDone,
        height: 40,
        radius: 12,
        fontSize: 13,
        onTap: onDone,
      ),
    ];
    final bar = FrostedPanel(
      radius: 24,
      padding: upright
          ? const EdgeInsets.all(8)
          : const EdgeInsetsDirectional.fromSTEB(16, 6, 6, 6),
      child: upright
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: hint,
                ),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: all,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ...buttons,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: hint),
                const SizedBox(width: 8),
                all,
                const SizedBox(width: 6),
                ...buttons,
              ],
            ),
    );
    if (e.drawer == EditorDrawer.none) return bar;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        bar,
        const SizedBox(height: 8),
        Flexible(
          child: FrostedPanel(
            radius: 20,
            width: 360,
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (e.drawer == EditorDrawer.list) ...[
                    MarksList(editor: e, page: page, onGoTo: onGoTo),
                    if (e.edited)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: SoftButton(
                          icon: TablerIcons.restore,
                          label: l10n.annotationDiscardChanges,
                          height: 36,
                          radius: 10,
                          fontSize: 13,
                          onTap: e.discard,
                        ),
                      ),
                  ] else
                    PedalPage(editor: e, run: run),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
