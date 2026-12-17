import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/choice_menu.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/general_settings.dart';
import 'display_rows.dart';

/// Turn by in Scroll view: a button naming the Scroll step, which opens a
/// menu of all of them, beside Stop at splits, which adds stops at each
/// page's split line to whatever the step is. Both belong to the display
/// mode. Line by line never stops at splits, so the button is off then.
class ScrollTurnByRow extends StatelessWidget {
  const ScrollTurnByRow({
    required this.step,
    required this.halfTurns,
    required this.onHalfTurns,
    required this.onStep,
    super.key,
  });

  final ScrollStep step;
  final bool halfTurns;
  final ValueChanged<bool> onHalfTurns;

  final ValueChanged<ScrollStep> onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final line = step == ScrollStep.line;
    return DisplayRow(
      label: l10n.displayTurnBy,
      note: line
          ? l10n.displayLineIgnoresSplits
          : halfTurns
          ? l10n.displayHalfTurnsHint
          : null,
      child: SizedBox(
        height: displayRowHeight,
        child: Row(
          spacing: 6,
          // Fill the row's height, as DisplaySegments' segments do.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 3,
              child: Builder(
                builder: (anchor) => _Segment(
                  on: true,
                  icon: TablerIcons.arrows_vertical,
                  label: step.short(l10n),
                  trailing: TablerIcons.chevron_down,
                  semantics: '${l10n.settingsScrollStep}: ${step.label(l10n)}',
                  onTap: () => _pick(anchor, step),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Opacity(
                opacity: line ? 0.35 : 1,
                child: _Segment(
                  on: halfTurns && !line,
                  icon: halfTurns && !line
                      ? TablerIcons.square_check
                      : TablerIcons.square,
                  label: l10n.displayStopAtSplits,
                  toggle: true,
                  onTap: line ? null : () => onHalfTurns(!halfTurns),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Opens the step menu under [anchor].
  Future<void> _pick(BuildContext anchor, ScrollStep current) async {
    final l10n = anchor.l10n;
    final picked = await showChoiceMenu(
      anchor,
      title: l10n.settingsScrollStep,
      choices: MenuChoice.of(
        ScrollStep.values,
        current: current,
        label: (s) => s.label(l10n),
        hint: (s) => s.hint(l10n),
        onPick: onStep,
      ),
    );
    picked?.onPick();
  }
}

/// One of the row's two buttons, styled like a [DisplaySegments] segment.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.on,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.semantics,
    this.toggle = false,
  });

  final bool on;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final IconData? trailing;
  final String? semantics;

  /// An on/off button rather than a menu button.
  final bool toggle;

  @override
  Widget build(BuildContext context) {
    final color = on ? EncoreColors.amber : EncoreColors.textPrimary;
    return Semantics(
      button: true,
      toggled: toggle ? on : null,
      enabled: onTap != null,
      label: semantics,
      excludeSemantics: semantics != null,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.fill,
        border: Border.all(
          color: on
              ? EncoreColors.amber.withValues(alpha: 0.5)
              : Colors.transparent,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: trailing == null
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              AppIcon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Flexible(
                fit: trailing == null ? FlexFit.loose : FlexFit.tight,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              if (trailing case final t?) AppIcon(t, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
