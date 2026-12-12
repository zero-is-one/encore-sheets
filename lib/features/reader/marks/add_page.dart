import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'panel_parts.dart';
import 'score_marks.dart';

/// The panel's Add page: each kind of link, saying where it lands, then
/// the button actions in groups that open in place. Tap one, then the
/// page; or drag it onto the page.
class AddPage extends StatefulWidget {
  const AddPage({required this.editor, super.key});

  final ActionButtonsEditor editor;

  @override
  State<AddPage> createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> {
  /// The groups open; the one holding the action being placed opens too.
  final _open = <ActionGroup>{};

  ActionButtonsEditor get _e => widget.editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final linking =
        _e.target == null &&
        _e.placing != Placing.nothing &&
        _e.placing != Placing.button;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.marksAddHint,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
        PanelLabel(l10n.marksNewLink),
        for (final t in LinkTile.values)
          AddRow(
            icon: t.icon,
            label: t.label(l10n),
            hint: t.hint(l10n),
            color: EncoreColors.amber,
            drop: LinkTileDrop(t),
            on: linking && _e.linkName == t.defaultName(l10n),
            onTap: () =>
                _e.startLink(t.defaultName(l10n), landsAtStart: t.landsAtStart),
          ),
        PanelLabel(l10n.marksNewButton),
        for (final g in ActionGroup.values) ..._group(l10n, g),
      ],
    );
  }

  List<Widget> _group(AppLocalizations l10n, ActionGroup g) {
    final arming = _e.placing == Placing.button ? _e.arming : null;
    final open =
        _open.contains(g) || (arming != null && ActionGroup.of(arming) == g);
    return [
      Tap(
        onTap: () => setState(() => open ? _open.remove(g) : _open.add(g)),
        radius: 10,
        color: EncoreColors.fill,
        child: Container(
          height: 44,
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              AppIcon(g.icon, size: 15, color: EncoreColors.sky),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  g.label(l10n),
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${g.actions.length}',
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textMuted,
                ),
              ),
              const SizedBox(width: 6),
              AppIcon(
                open ? TablerIcons.chevron_down : TablerIcons.chevron_right,
                size: 13,
                color: EncoreColors.textMuted,
              ),
            ],
          ),
        ),
      ),
      if (open)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 14, bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in g.actions)
                AddRow(
                  icon: a.icon,
                  label: a.label(l10n),
                  color: EncoreColors.sky,
                  drop: ButtonTileDrop(a),
                  on: arming == a,
                  onTap: () => _e.armButton(a),
                ),
            ],
          ),
        ),
    ];
  }
}
