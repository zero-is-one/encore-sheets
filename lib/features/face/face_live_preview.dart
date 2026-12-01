import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/settings/app_prefs.dart';
import 'face_gestures.dart';
import 'face_turner.dart';

/// The Face gestures page's camera panel: whether the camera sees a face,
/// how strong the current gesture is against the threshold, and the last
/// step it made, so the threshold can be tuned by trying it.
class FaceLivePreview extends StatelessWidget {
  const FaceLivePreview({required this.turner, super.key});

  final FaceTurner turner;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([turner, turner.prefs]),
      builder: (context, _) {
        final l10n = context.l10n;
        final prefs = turner.prefs;
        final live = turner.running;
        final face = live && turner.seesFace;
        final hint = switch (prefs.mode) {
          FaceMode.head => l10n.faceHintHead,
          FaceMode.wink => l10n.faceHintWink,
          FaceMode.mouth => l10n.faceHintMouth,
        };
        final status = !live
            ? (prefs.on ? l10n.faceStartingCamera : l10n.faceCameraOff)
            : face
            ? l10n.faceFound
            : l10n.faceWatchingNoFace;
        final accent = face ? EncoreColors.emerald : EncoreColors.white(0.4);
        return Container(
          height: 150,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: live ? EncoreColors.emerald : EncoreColors.white(0.1),
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: AppIcon(
                  TablerIcons.face_id,
                  size: 56,
                  color: face ? EncoreColors.emerald : EncoreColors.white(0.25),
                ),
              ),
              PositionedDirectional(
                start: 12,
                top: 10,
                child: Text(
                  status,
                  style: EncoreText.sans(
                    size: 11.5,
                    weight: FontWeight.w600,
                    color: accent,
                  ),
                ),
              ),
              if (live && turner.lastStep != null)
                PositionedDirectional(
                  end: 12,
                  top: 10,
                  child: Text(
                    turner.lastStep == FaceStep.next
                        ? l10n.faceLastNext
                        : l10n.faceLastPrevious,
                    style: EncoreText.sans(
                      size: 11.5,
                      color: EncoreColors.white(0.6),
                    ),
                  ),
                ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Column(
                  spacing: 8,
                  children: [
                    if (live)
                      _LevelMeter(
                        level: face ? turner.level : 0,
                        trigger: triggerFor(prefs.threshold),
                      ),
                    Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: EncoreText.sans(
                        size: 12,
                        color: EncoreColors.white(0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A bar for the gesture strength with a tick where it triggers a turn.
class _LevelMeter extends StatelessWidget {
  const _LevelMeter({required this.level, required this.trigger});

  final double level;
  final double trigger;

  @override
  Widget build(BuildContext context) {
    final over = level >= trigger;
    return Semantics(
      label: context.l10n.faceLevelSemantics(
        (level * 100).round(),
        (trigger * 100).round(),
      ),
      child: SizedBox(
        height: 8,
        child: LayoutBuilder(
          builder: (context, c) => Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: EncoreColors.white(0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Container(
                width: c.maxWidth * level.clamp(0.0, 1.0),
                decoration: BoxDecoration(
                  color: over ? EncoreColors.emerald : EncoreColors.amber,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              // The fill grows from the start side (Stack's default
              // alignment), so the tick is measured from the start too.
              PositionedDirectional(
                start: (c.maxWidth * trigger - 1).clamp(0.0, c.maxWidth - 2),
                top: 0,
                bottom: 0,
                child: Container(width: 2, color: EncoreColors.white(0.85)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
