import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'action_picker.dart';
import 'beside_popover.dart';
import 'editor_bar.dart';
import 'link_details.dart';
import 'link_navigation.dart';
import 'mark_card.dart';

/// The Buttons editor over the reader (while nothing is being placed):
/// its bar across the top, and beside the tap that opened it either the
/// menu for an empty spot ("What happens when you tap here?") or the
/// selected mark's card. On a narrow screen the menu and card rise from
/// the bottom instead, above the keyboard while a field is typed in.
class ButtonsEditorLayer extends StatelessWidget {
  const ButtonsEditorLayer({
    required this.editor,
    required this.page,
    required this.run,
    required this.onGoTo,
    required this.onDone,
    required this.onPick,
    required this.onChange,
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

  /// Picked in the spot menu: put it at the spot.
  final ValueChanged<MarkChoice> onPick;

  /// Picked under a card's Change: what the selected mark does now.
  final ValueChanged<MarkChoice> onChange;
  final void Function(double size, SizeScope scope) onApplySize;
  final bool inSetlist;

  /// Narrower than this, the menu and card come up from the bottom.
  static const _besideFrom = 600.0;

  @override
  Widget build(BuildContext context) {
    final e = editor;
    final safe = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final open = e.spot != null || e.hasSelection;
    final panel = FrostedPanel(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: SingleChildScrollView(child: _content(context)),
    );
    return Stack(
      children: [
        Positioned(
          top: 16 + safe.top,
          left: 12 + safe.left,
          right: 12 + safe.right,
          bottom: 16 + math.max(safe.bottom, keyboard),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: EditorBar(
                editor: e,
                page: page,
                run: run,
                onGoTo: onGoTo,
                onDone: onDone,
              ),
            ),
          ),
        ),
        if (open && size.width >= _besideFrom)
          Positioned.fill(
            child: BesidePopover(
              anchor: e.anchor,
              margin: EdgeInsets.fromLTRB(
                12 + safe.left,
                // Turned sideways, a phone's keyboard leaves room for the
                // card only over the bar.
                (keyboard > 0 && PhoneScreen.sideways(context) ? 12 : 84) +
                    safe.top,
                12 + safe.right,
                12 + math.max(safe.bottom, keyboard),
              ),
              child: panel,
            ),
          )
        else if (open)
          Positioned(
            left: 8 + safe.left,
            right: 8 + safe.right,
            bottom: 8 + math.max(safe.bottom, keyboard),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(
                  160,
                  math.min(
                    size.height * 0.6,
                    size.height - keyboard - safe.top - 140,
                  ),
                ),
              ),
              child: panel,
            ),
          ),
      ],
    );
  }

  Widget _content(BuildContext context) {
    final l10n = context.l10n;
    final e = editor;
    if (e.spot != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.marksSpotTitle,
                  style: EncoreText.serif(size: TextSize.title),
                ),
              ),
              RoundIconButton(
                icon: TablerIcons.x,
                tooltip: l10n.commonClose,
                size: 36,
                iconSize: 14,
                background: EncoreColors.fillRaised,
                onTap: e.close,
              ),
            ],
          ),
          ActionPicker(onPick: onPick),
        ],
      );
    }
    return MarkCard(
      key: ObjectKey(e.selectedLink ?? e.selectedButton),
      editor: e,
      onChange: onChange,
      onApplySize: onApplySize,
      inSetlist: inSetlist,
    );
  }
}
