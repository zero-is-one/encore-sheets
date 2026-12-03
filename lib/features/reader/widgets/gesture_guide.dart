import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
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
    final l10n = context.l10n;
    final tiles = [
      if (prefs.tapZones)
        _Tile(
          kind: GestureKind.edges,
          title: l10n.guideEdgesTitle,
          body: l10n.guideEdgesBody,
        ),
      _Tile(
        kind: GestureKind.center,
        title: l10n.guideCenterTitle,
        body: l10n.guideCenterBody,
      ),
      if (prefs.holdForDisplay)
        _Tile(
          kind: GestureKind.hold,
          title: l10n.guideHoldTitle,
          body: l10n.guideHoldDisplayBody,
        ),
      _Tile(
        kind: GestureKind.twoFingers,
        title: l10n.guideTwoFingersTitle,
        body: _fingerBody(prefs.twoFingerTap, l10n.guideUndoBody, l10n),
      ),
      _Tile(
        kind: GestureKind.threeFingers,
        title: l10n.guideThreeFingersTitle,
        body: _fingerBody(prefs.threeFingerTap, l10n.guideRedoBody, l10n),
      ),
    ];
    return ReaderDialog(
      eyebrow: l10n.guideEyebrow,
      title: l10n.guideTitle,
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
          l10n.guideFooter,
          textAlign: TextAlign.center,
          style: EncoreText.sans(size: 11.5, color: EncoreColors.white(0.45)),
        ),
        const SizedBox(height: 16),
        AmberButton(
          label: l10n.guideGotIt,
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

/// What a tap with several fingers does while reading ([action]), then
/// while marking up ([annotating]: undo or redo).
String _fingerBody(
  FingerTapAction action,
  String annotating,
  AppLocalizations l10n,
) => action == FingerTapAction.nothing
    ? annotating
    : l10n.guideFingerBody(action.label(l10n), annotating);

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
