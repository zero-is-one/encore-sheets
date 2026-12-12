import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/general_settings.dart';
import 'display_rows.dart';

/// Turn by in Scroll view: a button naming the Scroll step, which opens a
/// menu of all of them, beside Stop at splits, which adds stops at each
/// page's split line to whatever the step is. The step is one setting for
/// every score ([GeneralSettings.scrollStep]); split stops are the score's
/// Half page ([halfTurns]). Line by line never stops at splits, so the
/// button is off then.
class ScrollTurnByRow extends StatelessWidget {
  const ScrollTurnByRow({
    required this.halfTurns,
    required this.onHalfTurns,
    required this.onStep,
    this.status,
    this.action,
    super.key,
  });

  final bool halfTurns;
  final ValueChanged<bool> onHalfTurns;

  /// Sets the Scroll step for every score.
  final ValueChanged<ScrollStep> onStep;

  final Widget? status;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final step = GeneralSettings.shared.scrollStep;
    final line = step == ScrollStep.line;
    return DisplayRow(
      label: l10n.displayTurnBy,
      status: status,
      action: action,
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
    final box = anchor.findRenderObject()! as RenderBox;
    final overlay = Overlay.of(anchor).context.findRenderObject()! as RenderBox;
    final rect = Rect.fromPoints(
      box.localToGlobal(box.size.bottomLeft(Offset.zero), ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    );
    final picked = await showMenu<ScrollStep>(
      context: anchor,
      position: RelativeRect.fromRect(rect, Offset.zero & overlay.size),
      color: EncoreColors.ink,
      constraints: const BoxConstraints(minWidth: 240, maxWidth: 310),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      items: [
        for (final s in ScrollStep.values) _item(l10n, s, s == current),
        const PopupMenuDivider(),
        PopupMenuItem<ScrollStep>(
          enabled: false,
          height: 36,
          child: Row(
            children: [
              AppIcon(
                TablerIcons.world,
                size: 13,
                color: EncoreColors.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.displayStepEveryScore,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (picked != null && picked != current) onStep(picked);
  }

  PopupMenuItem<ScrollStep> _item(
    AppLocalizations l10n,
    ScrollStep s,
    bool checked,
  ) {
    final hint = s.hint(l10n);
    return PopupMenuItem(
      value: s,
      height: hint == null ? 40 : 48,
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: checked
                ? const AppIcon(
                    TablerIcons.check,
                    size: 14,
                    color: EncoreColors.amber,
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.label(l10n),
                  style: EncoreText.sans(size: TextSize.callout),
                ),
                if (hint != null)
                  Text(
                    hint,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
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
