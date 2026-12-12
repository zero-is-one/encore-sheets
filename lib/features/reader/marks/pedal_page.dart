import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/pages/settings_controls.dart';
import 'action_buttons_editor.dart';
import 'link_look.dart';
import 'link_navigation.dart';
import 'panel_parts.dart';
import 'score_marks.dart';

/// The panel's pedal and looks page (behind ⋯): the order the pedal
/// follows links in (drag to reorder), which link it takes next, ignoring
/// links for this run, and how every link circle looks.
class PedalPage extends StatefulWidget {
  const PedalPage({required this.editor, required this.run, super.key});

  final ActionButtonsEditor editor;
  final LinkRun run;

  @override
  State<PedalPage> createState() => _PedalPageState();
}

class _PedalPageState extends State<PedalPage> {
  ActionButtonsEditor get _e => widget.editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final links = _e.marks.links;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelLabel(l10n.marksPedalOrder),
        if (links.isEmpty)
          Text(
            l10n.marksNoLinks,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textMuted,
            ),
          )
        else ...[
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: _e.moveLink,
            children: [
              for (final (i, l) in links.indexed)
                _row(l10n, i, l, key: ObjectKey(l)),
            ],
          ),
          ..._pedal(l10n, links),
        ],
        ..._look(l10n),
      ],
    );
  }

  Widget _row(AppLocalizations l10n, int i, JumpLink l, {required Key key}) {
    final run = widget.run;
    final next = !run.ignore && run.next == i;
    return Container(
      key: key,
      height: 44,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: i,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: AppIcon(
                TablerIcons.grip_vertical,
                size: 14,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: l.color.withValues(alpha: 0.5),
              shape: BoxShape.circle,
              border: Border.all(color: l.color, width: 1.5),
            ),
            child: Center(
              child: Text(
                '${i + 1}',
                style: EncoreText.sans(
                  size: TextSize.caption,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: TextSize.callout),
            ),
          ),
          if (next)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Text(
                l10n.marksLinkNext,
                style: EncoreText.sans(
                  size: TextSize.caption,
                  weight: FontWeight.w600,
                  color: EncoreColors.amber,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: Text(
              l10n.marksLinkRoute(l.from + 1, l.to + 1),
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Where "next link" stands, and ignoring links for this run.
  List<Widget> _pedal(AppLocalizations l10n, List<JumpLink> links) {
    final run = widget.run;
    return [
      PanelLabel(l10n.marksPedalNext),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < links.length; i++)
            _pick('${i + 1}', !run.ignore && run.next == i, () {
              setState(() {
                run
                  ..ignore = false
                  ..next = i;
              });
            }),
        ],
      ),
      const SizedBox(height: 10),
      _switchRow(
        l10n.marksIgnoreLinks,
        run.ignore,
        () => setState(() => run.ignore = !run.ignore),
      ),
    ];
  }

  Widget _pick(String label, bool on, VoidCallback onTap) => Tap(
    onTap: onTap,
    radius: 15,
    color: on ? EncoreColors.amber.withValues(alpha: 0.18) : EncoreColors.fill,
    border: Border.all(color: on ? EncoreColors.amber : EncoreColors.border),
    child: SizedBox(
      width: 44,
      height: 36,
      child: Center(
        child: Text(
          label,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: on ? EncoreColors.amber : EncoreColors.textPrimary,
          ),
        ),
      ),
    ),
  );

  Widget _switchRow(String label, bool value, VoidCallback onTap) => Row(
    children: [
      Expanded(
        child: Text(label, style: EncoreText.sans(size: TextSize.callout)),
      ),
      EncoreSwitch(value: value, onTap: onTap, label: label),
    ],
  );

  /// How every link circle looks (saved with the preferences).
  List<Widget> _look(AppLocalizations l10n) {
    final look = LinkLook.shared;
    return [
      ListenableBuilder(
        listenable: look,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelLabel(l10n.marksLinkLook),
            _switchRow(
              l10n.marksLinkOutline,
              look.outline,
              () => look.update(() => look.outline = !look.outline),
            ),
            const SizedBox(height: 10),
            _switchRow(
              l10n.marksLinkNumbers,
              look.numbers,
              () => look.update(() => look.numbers = !look.numbers),
            ),
            SettingsSlider(
              label: l10n.marksLinkFill,
              value: look.opacity,
              min: 0.1,
              valueLabel: '${(look.opacity * 100).round()}%',
              onChanged: (v) => look.update(() => look.opacity = v),
            ),
            SettingsSlider(
              label: l10n.marksLinkDefaultSize,
              value: look.size,
              min: LinkLook.minSize,
              max: LinkLook.maxSize,
              valueLabel: '${look.size.round()}',
              onChanged: (v) => look.update(() => look.size = v),
            ),
          ],
        ),
      ),
    ];
  }
}
