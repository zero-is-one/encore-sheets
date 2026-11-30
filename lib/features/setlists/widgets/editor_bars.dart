import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';
import 'editor_field.dart';

/// Top bar: back, the setlist's name (tap to edit), Share and Play.
class EditorTopBar extends StatefulWidget {
  const EditorTopBar({
    required this.model,
    required this.onBack,
    required this.onShare,
    required this.onPlay,
    super.key,
  });

  final SetlistEditorModel model;
  final VoidCallback onBack;
  final VoidCallback onShare;
  final VoidCallback onPlay;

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
    final name = widget.model.name.isEmpty
        ? 'Untitled setlist'
        : widget.model.name;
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
            message: 'Back',
            child: RoundIconButton(
              icon: TablerIcons.arrow_left,
              size: 44,
              iconSize: 16,
              background: Colors.transparent,
              foreground: EncoreColors.white(0.8),
              onTap: widget.onBack,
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
            message: 'Share',
            child: RoundIconButton(
              icon: TablerIcons.share,
              size: 44,
              iconSize: 15,
              background: EncoreColors.white(0.07),
              onTap: widget.onShare,
            ),
          ),
          const SizedBox(width: 8),
          AmberButton(
            label: 'Play',
            icon: TablerIcons.player_play_filled,
            height: 44,
            radius: 14,
            onTap: widget.onPlay,
          ),
        ],
      ),
    );
  }
}

/// Footer: "N pieces · M min total", the Perform switch and Play.
class EditorFooter extends StatelessWidget {
  const EditorFooter({required this.model, required this.onPlay, super.key});

  final SetlistEditorModel model;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final n = model.pieces;
        return Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: EncoreColors.ink,
            border: Border(top: BorderSide(color: EncoreColors.white(0.06))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$n ${n == 1 ? 'piece' : 'pieces'} · '
                  '${model.totalMinutes} min total',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 13,
                    weight: FontWeight.w500,
                    color: EncoreColors.white(0.7),
                  ),
                ),
              ),
              Text(
                'Perform',
                style: EncoreText.sans(
                  size: 13,
                  color: EncoreColors.white(0.7),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Start in performance mode',
                child: EncoreSwitch(
                  value: model.perform,
                  onTap: () =>
                      model.update(() => model.perform = !model.perform),
                ),
              ),
              const SizedBox(width: 16),
              AmberButton(
                label: 'Play',
                icon: TablerIcons.player_play_filled,
                height: 44,
                radius: 14,
                glow: true,
                onTap: onPlay,
              ),
            ],
          ),
        );
      },
    );
  }
}
