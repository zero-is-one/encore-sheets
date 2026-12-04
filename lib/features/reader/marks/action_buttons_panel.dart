import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'button_details.dart';
import 'buttons_tab.dart';
import 'link_details.dart';
import 'link_navigation.dart';
import 'links_tab.dart';

/// The Links & Buttons panel (Tools › Links & Buttons): Links and Buttons
/// tabs, each with tiles to place one (tap a tile then the page, or drag
/// it there) and the score's list; the selected link or button's settings
/// below; Undo, Discard changes and Done. While a link waits for where it
/// lands, the pager turns pages (as the pedal and keys do).
class ActionButtonsPanel extends StatelessWidget {
  const ActionButtonsPanel({
    required this.editor,
    required this.page,
    required this.pageCount,
    required this.run,
    required this.onStep,
    required this.onDone,
    required this.onApplySize,
    this.inSetlist = false,
    super.key,
  });

  final ActionButtonsEditor editor;

  /// 0-based page showing, and how many pages the score has.
  final int page;
  final int pageCount;
  final LinkRun run;
  final ValueChanged<int> onStep;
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
    return FrostedPanel(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.toolsActionButtons,
                  style: EncoreText.serif(size: 19),
                ),
              ),
              if (e.canUndo)
                RoundIconButton(
                  icon: TablerIcons.arrow_back_up,
                  size: 34,
                  iconSize: 15,
                  background: EncoreColors.white(0.08),
                  onTap: e.undo,
                ),
              const SizedBox(width: 8),
              AmberButton(
                label: l10n.commonDone,
                height: 34,
                radius: 10,
                fontSize: 13,
                onTap: onDone,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _tabs(l10n),
          if (e.placing != Placing.nothing) _placingHint(l10n),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (e.tab == ActionTab.links)
                    LinksTab(editor: e, run: run, page: page)
                  else
                    ButtonsTab(editor: e, page: page),
                  if (e.selectedLink case final l?)
                    LinkDetails(
                      key: ObjectKey(l),
                      editor: e,
                      link: l,
                      inSetlist: inSetlist,
                      onApplySize: onApplySize,
                    ),
                  if (e.selectedButton case final b?)
                    ButtonDetails(key: ObjectKey(b), editor: e, button: b),
                  if (e.edited)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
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
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs(AppLocalizations l10n) {
    Widget tab(ActionTab t, String label, int count) {
      final on = editor.tab == t;
      return Expanded(
        child: Tap(
          onTap: () => editor.showTab(t),
          radius: 9,
          color: on ? EncoreColors.white(0.12) : Colors.transparent,
          child: SizedBox(
            height: 36,
            child: Center(
              child: Text(
                '$label · $count',
                style: EncoreText.sans(
                  size: 13.5,
                  weight: on ? FontWeight.w600 : FontWeight.w500,
                  color: on ? EncoreColors.amber : EncoreColors.white(0.65),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final m = editor.marks;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          tab(ActionTab.links, l10n.marksTabLinks, m.links.length),
          const SizedBox(width: 4),
          tab(ActionTab.buttons, l10n.marksTabButtons, m.buttons.length),
        ],
      ),
    );
  }

  /// What the next tap on the page does, with the pager while choosing
  /// where a link lands.
  Widget _placingHint(AppLocalizations l10n) {
    final e = editor;
    final text = switch (e.placing) {
      Placing.linkStart => l10n.marksPlaceLinkStart,
      Placing.linkLanding => l10n.marksPlaceLinkLanding,
      Placing.button => l10n.marksPlaceButton(e.arming?.label(l10n) ?? ''),
      Placing.nothing => '',
    };
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: EncoreColors.amber.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            text,
            style: EncoreText.sans(size: 13, color: EncoreColors.amber),
          ),
          const SizedBox(height: 10),
          Row(
            // Pages run left to right in every language: the pager never
            // mirrors.
            textDirection: TextDirection.ltr,
            children: [
              if (e.placing == Placing.linkLanding) ...[
                RoundIconButton(
                  icon: TablerIcons.chevron_left,
                  size: 36,
                  iconSize: 14,
                  background: EncoreColors.white(0.08),
                  onTap: () => onStep(-1),
                ),
                Expanded(
                  child: Text(
                    l10n.readerPagerLabel(page + 1, pageCount),
                    textAlign: TextAlign.center,
                    style: EncoreText.sans(size: 13),
                  ),
                ),
                RoundIconButton(
                  icon: TablerIcons.chevron_right,
                  size: 36,
                  iconSize: 14,
                  background: EncoreColors.white(0.08),
                  onTap: () => onStep(1),
                ),
                const SizedBox(width: 10),
              ] else
                const Spacer(),
              SoftButton(
                label: l10n.commonCancel,
                height: 34,
                radius: 10,
                fontSize: 12.5,
                onTap: () => e.update(e.cancelPlacing),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
