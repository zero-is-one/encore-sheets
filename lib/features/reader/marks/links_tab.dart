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

/// The Links tab: tiles for a new link, the score's links in order (drag
/// to reorder, the order pedals follow; tap to select, ✕ to delete),
/// where the pedal's "next link" is, and how link circles look.
class LinksTab extends StatefulWidget {
  const LinksTab({
    required this.editor,
    required this.run,
    required this.page,
    super.key,
  });

  final ActionButtonsEditor editor;
  final LinkRun run;
  final int page;

  @override
  State<LinksTab> createState() => _LinksTabState();
}

class _LinksTabState extends State<LinksTab> {
  bool _lookOpen = false;

  ActionButtonsEditor get _e => widget.editor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final links = _e.marks.links;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelLabel(l10n.marksNewLink),
        TileGrid(
          children: [
            for (final t in LinkTile.values)
              ActionTile(
                icon: TablerIcons.link,
                label: t.label(l10n),
                color: EncoreColors.amber,
                drop: LinkTileDrop(t),
                on:
                    _e.target == null &&
                    _e.placing != Placing.nothing &&
                    _e.placing != Placing.button &&
                    _e.linkName == t.defaultName(l10n),
                onTap: () => _e.startLink(t.defaultName(l10n)),
              ),
          ],
        ),
        PanelLabel(l10n.marksLinksInScore),
        if (links.isEmpty)
          Text(
            l10n.marksNoLinks,
            style: EncoreText.sans(size: 13, color: EncoreColors.white(0.45)),
          )
        else
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: _e.moveLink,
            children: [
              for (final (i, l) in links.indexed)
                _row(context, i, l, key: ObjectKey(l)),
            ],
          ),
        if (links.isNotEmpty) ..._pedal(l10n, links),
        _look(l10n),
      ],
    );
  }

  Widget _row(BuildContext context, int i, JumpLink l, {required Key key}) {
    final l10n = context.l10n;
    final on = identical(_e.selectedLink, l);
    final next = !widget.run.ignore && widget.run.next == i;
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 4),
      child: Tap(
        onTap: () => _e.selectLink(on ? null : l),
        radius: 10,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.12)
            : Colors.transparent,
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: AppIcon(
                    TablerIcons.grip_vertical,
                    size: 14,
                    color: EncoreColors.white(0.35),
                  ),
                ),
              ),
              _number(i + 1, l.color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13.5),
                ),
              ),
              if (next)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: Text(
                    l10n.marksLinkNext,
                    style: EncoreText.sans(
                      size: 11,
                      weight: FontWeight.w600,
                      color: EncoreColors.amber,
                    ),
                  ),
                ),
              Text(
                l10n.marksLinkRoute(l.from + 1, l.to + 1),
                style: EncoreText.sans(
                  size: 11.5,
                  color: EncoreColors.white(0.5),
                ),
              ),
              RoundIconButton(
                icon: TablerIcons.x,
                size: 30,
                iconSize: 11,
                background: Colors.transparent,
                onTap: () => _e.deleteLink(l),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _number(int n, Color c) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: c.withValues(alpha: 0.5),
      shape: BoxShape.circle,
      border: Border.all(color: c, width: 1.5),
    ),
    child: Center(
      child: Text(
        '$n',
        style: EncoreText.sans(size: 11, weight: FontWeight.w700),
      ),
    ),
  );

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
    color: on
        ? EncoreColors.amber.withValues(alpha: 0.18)
        : EncoreColors.white(0.06),
    border: Border.all(
      color: on ? EncoreColors.amber : EncoreColors.white(0.1),
    ),
    child: SizedBox(
      width: 36,
      height: 30,
      child: Center(
        child: Text(
          label,
          style: EncoreText.sans(
            size: 12.5,
            color: on ? EncoreColors.amber : EncoreColors.white(0.8),
          ),
        ),
      ),
    ),
  );

  Widget _switchRow(String label, bool value, VoidCallback onTap) => Row(
    children: [
      Expanded(child: Text(label, style: EncoreText.sans(size: 13.5))),
      EncoreSwitch(value: value, onTap: onTap),
    ],
  );

  /// How every link circle looks (saved with the preferences).
  Widget _look(AppLocalizations l10n) {
    final look = LinkLook.shared;
    return ListenableBuilder(
      listenable: look,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Tap(
            onTap: () => setState(() => _lookOpen = !_lookOpen),
            radius: 8,
            child: Row(
              children: [
                Expanded(child: PanelLabel(l10n.marksLinkLook)),
                AppIcon(
                  _lookOpen ? TablerIcons.chevron_up : TablerIcons.chevron_down,
                  size: 13,
                  color: EncoreColors.white(0.5),
                ),
              ],
            ),
          ),
          if (_lookOpen) ...[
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
        ],
      ),
    );
  }
}
