import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/pages/settings_controls.dart';
import 'score_marks.dart';

/// Wait first on a button's card: how long it waits before it acts, in
/// seconds or bars. Each change goes to [onChange], one undo step each.
class ButtonWaitField extends StatelessWidget {
  const ButtonWaitField({
    required this.button,
    required this.onChange,
    super.key,
  });

  final PageButton button;
  final ValueChanged<VoidCallback> onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final b = button;
    Widget step(IconData icon, String tooltip, int to) {
      final can = to >= 0 && to <= b.waitUnit.most;
      return RoundIconButton(
        icon: icon,
        tooltip: tooltip,
        size: 36,
        background: EncoreColors.fillRaised,
        foreground: can ? Colors.white : EncoreColors.disabledText,
        onTap: can ? () => onChange(() => b.wait = to) : null,
      );
    }

    return Wrap(
      spacing: 14,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            step(TablerIcons.minus, l10n.marksWaitShorter, b.wait - 1),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 72),
              child: Text(
                b.wait == 0
                    ? l10n.commonNone
                    : switch (b.waitUnit) {
                        WaitUnit.seconds => l10n.marksWaitShortSeconds(b.wait),
                        WaitUnit.bars => l10n.marksWaitBars(b.wait),
                      },
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            step(TablerIcons.plus, l10n.marksWaitLonger, b.wait + 1),
          ],
        ),
        ChoiceChips<WaitUnit>(
          options: WaitUnit.values,
          selected: b.waitUnit,
          label: (u) => u.label(l10n),
          onSelect: (u) {
            if (u == b.waitUnit) return;
            onChange(() {
              b
                ..waitUnit = u
                ..wait = b.wait.clamp(0, u.most);
            });
          },
        ),
      ],
    );
  }
}
