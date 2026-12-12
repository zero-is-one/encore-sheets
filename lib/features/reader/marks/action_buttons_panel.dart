import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'add_page.dart';
import 'button_details.dart';
import 'link_details.dart';
import 'link_navigation.dart';
import 'marks_list.dart';
import 'pedal_page.dart';

/// The Links & Buttons panel (Tools › Links & Buttons). It shows one thing
/// at a time: the list of everything in the score, grouped by page, with
/// Add below it; the Add page; a selected link or button's settings; or
/// the pedal and looks page (behind ⋯). Every page but the list has a back
/// arrow. Undo and Done stay in the header. Pages turn as they do while
/// reading (swipe, pedal, keys). While a tap places something the reader
/// shows a `PlacingBar` in its place, to keep the page clear.
class ActionButtonsPanel extends StatelessWidget {
  const ActionButtonsPanel({
    required this.editor,
    required this.page,
    required this.run,
    required this.onGoTo,
    required this.onDone,
    required this.onApplySize,
    this.inSetlist = false,
    super.key,
  });

  final ActionButtonsEditor editor;

  /// 0-based page showing.
  final int page;
  final LinkRun run;
  final ValueChanged<int> onGoTo;
  final VoidCallback onDone;
  final void Function(double size, SizeScope scope) onApplySize;
  final bool inSetlist;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([editor, editor.marks]),
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final l10n = context.l10n;
    final e = editor;
    final list = !e.hasSelection && e.view == PanelView.list;
    final Widget body;
    if (e.selectedLink case final l?) {
      body = LinkDetails(
        key: ObjectKey(l),
        editor: e,
        link: l,
        inSetlist: inSetlist,
        onApplySize: onApplySize,
      );
    } else if (e.selectedButton case final b?) {
      body = ButtonDetails(key: ObjectKey(b), editor: e, button: b);
    } else {
      body = switch (e.view) {
        PanelView.list => MarksList(editor: e, page: page, onGoTo: onGoTo),
        PanelView.add => AddPage(editor: e),
        PanelView.pedal => PedalPage(editor: e, run: run),
      };
    }
    return FrostedPanel(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(l10n, list),
          const SizedBox(height: 4),
          Flexible(child: SingleChildScrollView(child: body)),
          if (list) ...[
            const SizedBox(height: 12),
            AmberButton(
              icon: TablerIcons.plus,
              label: l10n.marksAdd,
              height: 44,
              radius: 12,
              fontSize: 14,
              onTap: () => e.show(PanelView.add),
            ),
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
          ],
        ],
      ),
    );
  }

  Widget _header(AppLocalizations l10n, bool list) {
    final e = editor;
    final String title;
    if (e.selectedLink case final l?) {
      title = l.label.isEmpty ? l10n.marksLinkNameAnywhere : l.label;
    } else if (e.selectedButton case final b?) {
      title = b.label.isEmpty ? b.action.label(l10n) : b.label;
    } else {
      title = switch (e.view) {
        PanelView.list => l10n.toolsActionButtons,
        PanelView.add => l10n.marksAddTitle,
        PanelView.pedal => l10n.marksPedalTitle,
      };
    }
    RoundIconButton round(IconData icon, String tip, VoidCallback onTap) =>
        RoundIconButton(
          icon: icon,
          tooltip: tip,
          size: 36,
          iconSize: 15,
          background: EncoreColors.fillRaised,
          onTap: onTap,
        );
    return Row(
      children: [
        if (!list) ...[
          round(TablerIcons.arrow_left, l10n.commonBack, e.back),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: TextSize.title),
          ),
        ),
        if (list) ...[
          round(
            TablerIcons.dots,
            l10n.marksPedalTitle,
            () => e.show(PanelView.pedal),
          ),
          const SizedBox(width: 8),
        ],
        if (e.canUndo) ...[
          round(TablerIcons.arrow_back_up, l10n.commonUndo, e.undo),
          const SizedBox(width: 8),
        ],
        AmberButton(
          label: l10n.commonDone,
          height: 36,
          radius: 10,
          fontSize: 13,
          onTap: onDone,
        ),
      ],
    );
  }
}
