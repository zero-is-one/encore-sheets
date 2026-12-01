import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'piano_controller.dart';
import 'piano_keyboard.dart';
import 'piano_range_strip.dart';
import 'piano_settings_popover.dart';

/// The piano docked across the bottom of the reader, under the score: a
/// toolbar (resize handle, sustain pedal, range strip, settings, close)
/// over the keys. Drag the toolbar up or down to make the keys taller or
/// shorter. Nothing shows while the piano is closed.
class PianoDock extends StatelessWidget {
  const PianoDock({required this.piano, required this.maxHeight, super.key});

  final PianoController piano;

  /// Room the reader can give the whole dock.
  final double maxHeight;

  static const toolbarHeight = 52.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: piano,
      builder: (context, _) {
        if (!piano.open) return const SizedBox.shrink();
        final bottom = MediaQuery.paddingOf(context).bottom;
        final maxKeys = maxHeight - toolbarHeight - bottom;
        final keys = piano.height.clamp(
          PianoController.minHeight,
          maxKeys < PianoController.minHeight
              ? PianoController.minHeight
              : maxKeys,
        );
        return LayoutBuilder(
          builder: (context, box) => ColoredBox(
            color: EncoreColors.night,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _toolbar(context, box.maxWidth, maxKeys),
                SizedBox(
                  height: keys,
                  child: PianoKeyboard(piano: piano),
                ),
                SizedBox(height: bottom),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _toolbar(BuildContext context, double width, double maxKeys) {
    final l10n = context.l10n;
    final safe = MediaQuery.paddingOf(context);
    // Dragging the bar up makes the keys taller.
    void resize(DragUpdateDetails d) =>
        piano.setHeight(piano.height - d.delta.dy, max: maxKeys);
    return GestureDetector(
      onVerticalDragUpdate: resize,
      child: Container(
        height: toolbarHeight,
        padding: EdgeInsets.only(left: 4 + safe.left, right: 4 + safe.right),
        decoration: BoxDecoration(
          color: EncoreColors.ink,
          border: Border(
            top: BorderSide(color: EncoreColors.white(0.1)),
            bottom: BorderSide(color: EncoreColors.white(0.06)),
          ),
        ),
        child: Row(
          spacing: 2,
          children: [
            Tooltip(
              message: l10n.pianoResize,
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeUpDown,
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: AppIcon(
                      TablerIcons.menu_2,
                      size: 20,
                      color: EncoreColors.white(0.6),
                    ),
                  ),
                ),
              ),
            ),
            PianoToolbarIcon(
              icon: TablerIcons.infinity,
              tooltip: l10n.pianoSustain,
              active: piano.pedal,
              onTap: piano.togglePedal,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: PianoRangeStrip(
                piano: piano,
                visible: width / piano.keyWidth,
              ),
            ),
            const SizedBox(width: 6),
            PianoSettingsButton(piano: piano),
            PianoToolbarIcon(
              icon: TablerIcons.x,
              tooltip: l10n.commonClose,
              onTap: piano.close,
            ),
          ],
        ),
      ),
    );
  }
}
