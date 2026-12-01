import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';

/// Recorder: a big record / stop button with the running time, then the
/// takes, newest first. Nothing is captured yet; it only times takes.
class RecorderPanel extends StatelessWidget {
  const RecorderPanel({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = tools;
    final recording = t.recording;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Tap(
            onTap: t.toggleRecording,
            radius: 36,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: EncoreColors.white(0.25), width: 3),
              ),
              child: Center(
                child: Container(
                  width: recording == null ? 52 : 26,
                  height: recording == null ? 52 : 26,
                  decoration: BoxDecoration(
                    color: EncoreColors.rose,
                    borderRadius: BorderRadius.circular(
                      recording == null ? 26 : 6,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          recording == null
              ? l10n.practiceRecorderTapToRecord
              : formatDuration(recording),
          textAlign: TextAlign.center,
          style: EncoreText.sans(
            size: recording == null ? 12 : 18,
            weight: recording == null ? FontWeight.w400 : FontWeight.w600,
            color: recording == null
                ? EncoreColors.white(0.5)
                : EncoreColors.rose,
          ),
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: EncoreColors.white(0.08)),
        if (t.micDenied)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              l10n.practiceRecorderMicDenied,
              textAlign: TextAlign.center,
              style: EncoreText.sans(size: 11.5, color: EncoreColors.amber),
            ),
          ),
        for (final take in t.takes.take(6))
          SizedBox(
            height: 40,
            child: Tap(
              onTap: () => t.playTake(take),
              radius: 8,
              child: Row(
                children: [
                  AppIcon(
                    t.playingTake == take
                        ? TablerIcons.player_stop
                        : TablerIcons.player_play,
                    size: 12,
                    color: take.path == null
                        ? EncoreColors.white(0.25)
                        : EncoreColors.white(0.7),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(take.name, style: EncoreText.sans(size: 13)),
                  ),
                  Text(
                    formatDuration(take.length),
                    style: EncoreText.sans(
                      size: 12,
                      color: EncoreColors.white(0.45),
                    ),
                  ),
                  if (take.path != null)
                    Tap(
                      onTap: () => t.deleteTake(take),
                      radius: 8,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: AppIcon(
                          TablerIcons.trash,
                          size: 12,
                          color: EncoreColors.white(0.4),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
