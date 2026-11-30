import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'gesture_illustration.dart';
import 'reader_dialogs.dart';

/// One-time guide to the reader's touch gestures, each with a small
/// drawing of where it lands. Gestures turned off in [prefs] are left out.
class GestureGuide extends StatelessWidget {
  const GestureGuide({required this.prefs, required this.onClose, super.key});

  final ReaderPrefs prefs;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      if (prefs.tapZones)
        const _Tile(
          kind: GestureKind.edges,
          title: 'Tap the edges',
          body: 'Turn back or forward.',
        ),
      const _Tile(
        kind: GestureKind.center,
        title: 'Tap the middle',
        body: 'Show or hide the controls.',
      ),
      const _Tile(
        kind: GestureKind.doubleTap,
        title: 'Double-tap',
        body: 'Paper, brightness and layout.',
      ),
      if (prefs.holdToAnnotate)
        const _Tile(
          kind: GestureKind.hold,
          title: 'Touch and hold',
          body: 'Write on the page.',
        ),
    ];
    return ReaderDialog(
      eyebrow: 'GESTURES',
      title: 'Reading a score',
      width: 440,
      onClose: onClose,
      children: [
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, box) {
            // Two columns where there's room, one on narrow windows.
            final columns = box.maxWidth >= 320 ? 2 : 1;
            final tileWidth = (box.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final tile in tiles)
                  SizedBox(width: tileWidth, child: tile),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Pedals and arrow keys turn pages too. Find this again in Reader '
          'settings.',
          textAlign: TextAlign.center,
          style: EncoreText.sans(size: 11.5, color: EncoreColors.white(0.45)),
        ),
        const SizedBox(height: 16),
        AmberButton(
          label: 'Got it',
          height: 44,
          radius: 12,
          fontSize: 14,
          expand: true,
          onTap: onClose,
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.kind, required this.title, required this.body});

  final GestureKind kind;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          GestureIllustration(kind: kind),
          const SizedBox(height: 12),
          Text(
            title,
            style: EncoreText.sans(size: 14, weight: FontWeight.w500),
          ),
          const SizedBox(height: 2),
          Text(
            body,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: 11.5,
              color: EncoreColors.white(0.5),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
