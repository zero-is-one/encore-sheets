import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/pages/settings_controls.dart';
import 'action_buttons_editor.dart';
import 'link_look.dart';
import 'link_marker.dart';
import 'panel_parts.dart';
import 'score_marks.dart';

/// Which links a size is given to.
enum SizeScope {
  score,
  setlist,
  everywhere;

  String label(AppLocalizations l10n) => switch (this) {
    score => l10n.marksSizeScopeScore,
    setlist => l10n.marksSizeScopeSetlist,
    everywhere => l10n.marksSizeScopeAll,
  };
}

/// The selected link's settings: its name, where it starts and lands
/// (place it again, or choose where it lands again), colour, size (with a
/// live preview; make it the default or give it to more links) and Delete.
class LinkDetails extends StatefulWidget {
  const LinkDetails({
    required this.editor,
    required this.link,
    required this.onApplySize,
    this.inSetlist = false,
    super.key,
  });

  final ActionButtonsEditor editor;
  final JumpLink link;
  final void Function(double size, SizeScope scope) onApplySize;
  final bool inSetlist;

  @override
  State<LinkDetails> createState() => _LinkDetailsState();
}

class _LinkDetailsState extends State<LinkDetails> {
  /// Typing the name, or sliding the size, is one step to undo.
  bool _named = false;
  bool _sized = false;

  ActionButtonsEditor get _e => widget.editor;
  JumpLink get _l => widget.link;

  void _setSize(double s) {
    _l.size = s.clamp(LinkLook.minSize, LinkLook.maxSize).roundToDouble();
    _e.changed();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final look = LinkLook.shared;
    final size = _l.size ?? look.size;
    final number = _e.marks.links.indexOf(_l) + 1;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: EncoreColors.amber.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelLabel(l10n.marksSelectedLink(number)),
          PanelField(
            value: _l.label,
            hint: l10n.marksLinkNameHint,
            onChanged: (v) {
              if (!_named) _e.record();
              _named = true;
              _l.label = v;
              _e.changed();
            },
          ),
          const SizedBox(height: 10),
          Text(
            l10n.marksLinkRouteLong(_l.from + 1, _l.to + 1),
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SoftButton(
                icon: TablerIcons.target_arrow,
                label: l10n.marksLinkReplace,
                height: 36,
                radius: 10,
                fontSize: 12.5,
                horizontal: 12,
                onTap: () => _e.replaceLink(_l),
              ),
              SoftButton(
                icon: TablerIcons.arrow_down,
                label: l10n.marksLinkReaim,
                height: 36,
                radius: 10,
                fontSize: 12.5,
                horizontal: 12,
                onTap: () => _e.reaimLink(_l),
              ),
            ],
          ),
          PanelLabel(l10n.marksButtonColour),
          Swatches(
            colors: linkColors,
            selected: _l.color,
            onSelect: (c) {
              _e.record();
              _l.color = c;
              _e.changed();
            },
          ),
          PanelLabel(l10n.marksLinkSize),
          Row(
            children: [
              SizedBox(
                width: LinkLook.maxSize * 2 + LinkMarker.reach * 2,
                height: LinkLook.maxSize * 2 + LinkMarker.reach * 2,
                child: Center(
                  child: IgnorePointer(
                    child: LinkMarker(
                      color: _l.color,
                      number: number,
                      radius: size,
                      look: look,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RoundIconButton(
                icon: TablerIcons.minus,
                tooltip: l10n.marksLinkSmaller,
                size: 32,
                iconSize: 12,
                background: EncoreColors.fillRaised,
                onTap: () {
                  _e.record();
                  _setSize(size - 2);
                },
              ),
              Expanded(
                child: Text(
                  '${size.round()}',
                  textAlign: TextAlign.center,
                  style: EncoreText.sans(
                    size: TextSize.subhead,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              RoundIconButton(
                icon: TablerIcons.plus,
                tooltip: l10n.marksLinkLarger,
                size: 32,
                iconSize: 12,
                background: EncoreColors.fillRaised,
                onTap: () {
                  _e.record();
                  _setSize(size + 2);
                },
              ),
            ],
          ),
          SettingsSlider(
            label: '',
            value: size,
            min: LinkLook.minSize,
            max: LinkLook.maxSize,
            valueLabel: '',
            onChanged: (v) {
              if (!_sized) _e.record();
              _sized = true;
              _setSize(v);
            },
          ),
          const SizedBox(height: 6),
          SoftButton(
            label: l10n.marksLinkSizeDefault,
            height: 34,
            radius: 10,
            fontSize: 12.5,
            onTap: () => look.update(() => look.size = size),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.marksLinkSizeApply,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in SizeScope.values)
                if (s != SizeScope.setlist || widget.inSetlist)
                  SoftButton(
                    label: s.label(l10n),
                    height: 32,
                    radius: 16,
                    fontSize: 12,
                    horizontal: 12,
                    onTap: () {
                      _e.record();
                      widget.onApplySize(size, s);
                    },
                  ),
            ],
          ),
          const SizedBox(height: 14),
          SoftButton(
            icon: TablerIcons.trash,
            label: l10n.marksLinkDelete,
            height: 36,
            radius: 10,
            fontSize: 13,
            onTap: () => _e.deleteLink(_l),
          ),
        ],
      ),
    );
  }
}
