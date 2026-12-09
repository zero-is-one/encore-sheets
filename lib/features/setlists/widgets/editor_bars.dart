import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';
import 'editor_field.dart';

/// Top bar: back, the setlist's name (tap to edit), Share, Play and Done.
/// Every way out saves the setlist; Done just closes, Play then opens it
/// in the reader.
class EditorTopBar extends StatefulWidget {
  const EditorTopBar({
    required this.model,
    required this.onBack,
    required this.onShare,
    required this.onPlay,
    required this.onDone,
    super.key,
  });

  final SetlistEditorModel model;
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
    // The default name is saved with the setlist, so it stays as stored.
    final name = widget.model.name.isEmpty
        ? 'Untitled setlist'
        : widget.model.name;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
      ),
      child: Row(
        children: [
          Tooltip(
            message: l10n.commonBack,
            // The back arrow points against the reading direction.
            child: Transform.flip(
              flipX: rtl,
              child: RoundIconButton(
                icon: TablerIcons.arrow_left,
                size: 44,
                iconSize: 16,
                background: Colors.transparent,
                foreground: EncoreColors.white(0.8),
                onTap: widget.onBack,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _editing
                ? EditorField(
                    controller: _name,
                    focusNode: _focus,
                    autofocus: true,
                    style: EncoreText.serif(size: 19),
                    onSubmitted: (_) => _finish(),
                  )
                : Tap(
                    onTap: () => setState(() => _editing = true),
                    radius: 10,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EncoreText.serif(size: 22),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppIcon(
                            TablerIcons.pencil,
                            size: 13,
                            color: EncoreColors.white(0.35),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: l10n.commonShare,
            child: RoundIconButton(
              icon: TablerIcons.share,
              size: 44,
              iconSize: 15,
              background: EncoreColors.white(0.07),
              onTap: widget.onShare,
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: l10n.setlistPlay,
            child: RoundIconButton(
              icon: TablerIcons.player_play_filled,
              size: 44,
              iconSize: 15,
              background: EncoreColors.white(0.07),
              onTap: widget.onPlay,
            ),
          ),
          const SizedBox(width: 8),
          AmberButton(
            label: l10n.commonDone,
            icon: TablerIcons.check,
            height: 44,
            radius: 14,
            onTap: widget.onDone,
          ),
        ],
      ),
    );
  }
}
