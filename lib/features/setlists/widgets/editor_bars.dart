import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';
import 'editor_field.dart';

/// Top bar: back, the setlist's name (tap to edit) over its folder and
/// label (tap for the details card), Add scores, Share, Play and Done.
/// Every way out saves the setlist; Done just closes, Play then opens it
/// in the reader. On a phone held upright the name has a line of its own
/// and the buttons are under it.
class EditorTopBar extends StatefulWidget {
  const EditorTopBar({
    required this.model,
    required this.adding,
    required this.onAddScores,
    required this.onDetails,
    required this.onBack,
    required this.onShare,
    required this.onPlay,
    required this.onDone,
    super.key,
  });

  /// Its height; on a phone held upright, that of the name's line.
  static const height = 72.0;

  /// The buttons' line and the space under it, on a phone held upright.
  static const _buttonsLine = 52.0;

  /// Where the name and what's under it start.
  static const nameStart = 64.0;

  final SetlistEditorModel model;

  /// The Scores dropdown is open.
  final bool adding;

  /// Opens or closes the Scores dropdown.
  final VoidCallback onAddScores;

  /// Opens the label, folder and notes card.
  final VoidCallback onDetails;
  final VoidCallback onBack;
  final VoidCallback onShare;
  final VoidCallback onPlay;
  final VoidCallback onDone;

  @override
  State<EditorTopBar> createState() => _EditorTopBarState();
}

class _EditorTopBarState extends State<EditorTopBar> {
  late final _name = TextEditingController(text: widget.model.name);
  final _focus = FocusNode();
  var _editing = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _editing) _finish();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _finish() => setState(() {
    _editing = false;
    widget.model.update(() => widget.model.name = _name.text.trim());
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final upright = PhoneScreen.upright(context);
    // Too narrow for its label: the button keeps its icon.
    final roomy = upright || MediaQuery.sizeOf(context).width >= 680;
    final gap = SizedBox(width: upright ? 4 : 8);
    final back = _back(l10n);
    final name = _editing ? _nameField() : _heading(l10n, centered: upright);
    final buttons = [
      RoundIconButton(
        tooltip: l10n.commonShare,
        icon: TablerIcons.share,
        size: 44,
        iconSize: 15,
        background: EncoreColors.fillRaised,
        onTap: widget.onShare,
      ),
      gap,
      RoundIconButton(
        tooltip: l10n.setlistPlay,
        icon: TablerIcons.player_play_filled,
        size: 44,
        iconSize: 15,
        background: EncoreColors.fillRaised,
        onTap: widget.onPlay,
      ),
      gap,
      if (upright)
        RoundIconButton(
          tooltip: l10n.commonDone,
          icon: TablerIcons.check,
          size: 44,
          iconSize: 18,
          background: EncoreColors.amber,
          foreground: EncoreColors.ink,
          onTap: widget.onDone,
        )
      else
        AmberButton(
          label: l10n.commonDone,
          icon: TablerIcons.check,
          height: 44,
          radius: 14,
          onTap: widget.onDone,
        ),
    ];
    return Container(
      height: upright
          ? EditorTopBar.height + EditorTopBar._buttonsLine
          : EditorTopBar.height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        border: Border(bottom: BorderSide(color: EncoreColors.divider)),
      ),
      child: upright
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: EditorTopBar.height,
                  child: Row(
                    children: [
                      back,
                      Expanded(child: name),
                      // As wide as the arrow: the name is centered.
                      SizedBox(width: _editing ? 0 : 44),
                    ],
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _addScores(l10n, roomy: true, arrow: false),
                      ),
                    ),
                    gap,
                    ...buttons,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                back,
                const SizedBox(width: 8),
                Expanded(child: name),
                const SizedBox(width: 8),
                _addScores(l10n, roomy: roomy, arrow: true),
                gap,
                ...buttons,
              ],
            ),
    );
  }

  // The back arrow points against the reading direction.
  Widget _back(AppLocalizations l10n) => Transform.flip(
    flipX: Directionality.of(context) == TextDirection.rtl,
    child: RoundIconButton(
      icon: TablerIcons.arrow_left,
      tooltip: l10n.commonBack,
      size: 44,
      iconSize: 16,
      background: Colors.transparent,
      foreground: EncoreColors.textPrimary,
      onTap: widget.onBack,
    ),
  );

  Widget _nameField() => EditorField(
    controller: _name,
    focusNode: _focus,
    autofocus: true,
    style: EncoreText.serif(size: TextSize.title),
    // At once: a tap on Done, on a touchscreen, leaves the field without
    // ending the edit first.
    onChanged: (v) => widget.model.update(() => widget.model.name = v),
    onSubmitted: (_) => _finish(),
  );

  /// The name, and under it the folder and label.
  Widget _heading(
    AppLocalizations l10n, {
    required bool centered,
  }) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) {
      final m = widget.model;
      final folder = m.folder.trim();
      final label = m.label.trim();
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Tap(
            onTap: () => setState(() => _editing = true),
            radius: 8,
            minHit: 0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Text(
                // The default name is saved with the setlist, so it stays
                // as stored.
                m.name.isEmpty ? 'Untitled setlist' : m.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.serif(size: TextSize.headline, height: 1.2),
              ),
            ),
          ),
          Tap(
            onTap: widget.onDetails,
            tooltip: l10n.setlistEditDetails,
            radius: 8,
            minHit: 0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  _faint(TablerIcons.folder),
                  Flexible(
                    child: Text(
                      [
                        folder.isEmpty ? l10n.setlistFilterNoFolder : folder,
                        if (label.isNotEmpty) label,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textTertiary,
                      ),
                    ),
                  ),
                  if (m.notes.trim().isNotEmpty) _faint(TablerIcons.notes),
                  _faint(TablerIcons.chevron_down),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _faint(IconData icon) =>
      AppIcon(icon, size: 12, color: EncoreColors.textTertiary);

  Widget _addScores(
    AppLocalizations l10n, {
    required bool roomy,
    required bool arrow,
  }) {
    final label = widget.adding
        ? l10n.setlistHideScores
        : l10n.setlistAddScores;
    return SizedBox(
      height: 44,
      child: Tap(
        key: const ValueKey('add-scores'),
        onTap: widget.onAddScores,
        tooltip: roomy ? null : label,
        selected: widget.adding,
        radius: 14,
        color: widget.adding
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.fillRaised,
        border: Border.all(
          color: widget.adding ? EncoreColors.amber : Colors.transparent,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              if (!widget.adding)
                const AppIcon(TablerIcons.plus, color: EncoreColors.amber)
              else if (!roomy)
                const AppIcon(TablerIcons.x, color: EncoreColors.amber),
              if (roomy)
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      weight: FontWeight.w600,
                      color: EncoreColors.amber,
                    ),
                  ),
                ),
              if (arrow && !widget.adding)
                const AppIcon(
                  TablerIcons.chevron_down,
                  size: 12,
                  color: EncoreColors.amber,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
