import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_gestures.dart';
import '../reader_models.dart';
import '../settings/app_prefs.dart';
import 'gesture_illustration.dart';
import 'reader_dialogs.dart';

/// One-time guide to the reader's touch gestures, each with a small
/// drawing of where it lands. Gestures that do nothing in [prefs] are left
/// out.
class GestureGuide extends StatelessWidget {
  const GestureGuide({required this.prefs, required this.onClose, super.key});

  final ReaderPrefs prefs;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The two-finger tap that starts marking up also stops it.
    final finishes =
        prefs.markupGestures[ReaderGesture.twoFingerTap] == MarkupAction.finish;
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
      for (final g in ReaderGesture.values)
        if (prefs.gestures.containsKey(g) ||
            (finishes && g == ReaderGesture.twoFingerTap))
          _Tile(
            kind: switch (g) {
              ReaderGesture.twoFingerTap => GestureKind.twoFingers,
              ReaderGesture.threeFingerTap => GestureKind.threeFingers,
              ReaderGesture.hold => GestureKind.hold,
              ReaderGesture.twoFingerHold => GestureKind.twoFingerHold,
              ReaderGesture.threeFingerHold => GestureKind.threeFingerHold,
            },
            title: g.label(l10n),
            body: _body(
              prefs.gestures[g],
              l10n,
              finishes: finishes && g == ReaderGesture.twoFingerTap,
            ),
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
          style: EncoreText.sans(
            size: TextSize.caption,
            color: EncoreColors.textMuted,
          ),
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

/// What a gesture does while reading ([action]), and that it stops marking
/// up when it [finishes].
String _body(
  ReaderAction? action,
  AppLocalizations l10n, {
  required bool finishes,
}) {
  final does = switch (action) {
    null => '',
    ReaderAction.markup => l10n.readerZoneMarkup,
    _ => action.label(l10n),
  };
  if (finishes) {
    final finish = l10n.guideFinishBody;
    return action == null ? finish : l10n.guideFingerBody(does, finish);
  }
  return action == ReaderAction.display ? l10n.guideHoldDisplayBody : does;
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
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          GestureIllustration(kind: kind),
          const SizedBox(height: 12),
          Text(
            title,
            style: EncoreText.sans(
              size: TextSize.body,
              weight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            body,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textMuted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
