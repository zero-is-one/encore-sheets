import 'dart:io';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/storage/pending_files.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';
import 'audio_player_card.dart';
import 'audio_setting_pop_outs.dart';
import 'audio_track_pop_outs.dart';
import 'pop_out.dart';
import 'still_playing_row.dart';

/// The Audio tool: the player for the loaded track or take, four tiles
/// opening Pitch and speed, Loop, Volume and While playing, the score's
/// tracks and takes (each with its menu), and Record a take beside Add a
/// track.
class AudioPanel extends StatelessWidget {
  const AudioPanel({required this.tools, super.key});

  final PracticeTools tools;

  /// Why the loaded track or take doesn't play.
  static String _failedNote(AppLocalizations l10n, String path, String name) =>
      PendingFiles.shared.contains(AudioLibrary.relative(path))
      ? l10n.scorePdfArrivingTitle(name)
      : File(path).existsSync()
      ? l10n.errorFileOther
      : l10n.errorFileMissing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final a = tools.audio;
    final t = tools.track;
    final sources = a.sources;
    final on = [
      t.stayOnScore,
      t.turnPages,
      t.keepPlayingAcrossScores,
    ].where((v) => v).length;
    Widget tile({
      required String label,
      required String value,
      required bool highlight,
      required Widget Function(VoidCallback close) content,
      bool end = false,
    }) => Expanded(
      child: PopOut(
        end: end,
        listenable: t,
        opener: (open, toggle) => PopOutTile(
          label: label,
          value: value,
          highlight: highlight,
          open: open,
          onTap: toggle,
        ),
        builder: (_, close) => content(close),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tools.carried != null) ...[
          StillPlayingRow(tools: tools),
          const SizedBox(height: 10),
        ],
        for (final note in [
          if (a.micDenied) l10n.practiceRecorderMicDenied,
          if (t.failedPath case final path?) _failedNote(l10n, path, t.name!),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              note,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.amber,
              ),
            ),
          ),
        if (a.current != null) ...[
          AudioPlayerCard(tools: tools),
          const SizedBox(height: 10),
          Row(
            spacing: 6,
            children: [
              tile(
                label: l10n.audioPitchSpeed,
                value: l10n.audioPitchSpeedValue(
                  speedPercent(t.speed),
                  signed(t.pitch),
                ),
                highlight: t.adjusted,
                content: (close) => PitchSpeedPopOut(track: t, close: close),
              ),
              tile(
                label: l10n.audioLoop,
                value: t.loopA == null
                    ? l10n.audioLoopNotSet
                    : !t.hasLoopPoints
                    ? l10n.audioLoopStartOnly(formatDuration(t.loopA!))
                    : t.loopOn
                    ? l10n.audioLoopRange(
                        formatDuration(t.loopA!),
                        formatDuration(t.loopB!),
                      )
                    : l10n.commonOff,
                highlight: t.looping,
                end: true,
                content: (close) => LoopPopOut(track: t, close: close),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            spacing: 6,
            children: [
              tile(
                label: l10n.audioVolume,
                value: l10n.audioPercent('${(t.volume * 100).round()}'),
                highlight: t.volume < 1,
                content: (close) => VolumePopOut(track: t, close: close),
              ),
              tile(
                label: l10n.audioWhilePlaying,
                value: l10n.audioWhilePlayingCount(on),
                highlight: false,
                end: true,
                content: (close) => WhilePlayingPopOut(track: t, close: close),
              ),
            ],
          ),
        ] else if (a.recording == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
            child: Column(
              children: [
                AppIcon(
                  TablerIcons.headphones,
                  size: 26,
                  color: EncoreColors.iconFaint,
                ),
                const SizedBox(height: 10),
                Text(
                  audioEditable
                      ? l10n.audioNothingYet
                      : l10n.practicePinNoAudio,
                  textAlign: TextAlign.center,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Divider(height: 1, color: EncoreColors.divider),
        if (sources.isNotEmpty || a.recording != null) ...[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 10, 4, 6),
            child: Text(
              l10n.audioOnThisScore.toUpperCase(),
              style: EncoreText.label(color: EncoreColors.textTertiary),
            ),
          ),
          if (a.recording case final length?)
            _RecordingRow(
              text: '${nextTakeName(a.takes)} · ${formatDuration(length)}',
            ),
          // Every source, six rows tall and scrolling past that.
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 6 * 44),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final s in sources) _SourceRow(tools: tools, source: s),
              ],
            ),
          ),
        ],
        if (audioEditable) ...[
          const SizedBox(height: 8),
          Row(
            spacing: 6,
            children: [
              // A take would go with a score shared for a session (Ensemble).
              if ((a.scoreId ?? 0) >= 0)
                Expanded(child: _RecordButton(audio: a)),
              Expanded(
                child: PopOut(
                  end: true,
                  listenable: a,
                  opener: (open, toggle) => _PairButton(
                    label: l10n.audioAddTrack,
                    icon: const AppIcon(
                      TablerIcons.plus,
                      size: 13,
                      color: EncoreColors.amber,
                    ),
                    open: open,
                    onTap: toggle,
                  ),
                  builder: (_, close) =>
                      AddTrackPopOut(tools: tools, close: close),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The take being recorded, at the top of the list.
class _RecordingRow extends StatelessWidget {
  const _RecordingRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: Row(
      children: [
        const SizedBox(width: 8),
        const SizedBox.square(
          dimension: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: EncoreColors.rose,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          text,
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.rose,
          ),
        ),
      ],
    ),
  );
}

/// A track (amber dot) or take (rose dot): tap to load it; ⋯ opens its
/// menu.
class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.tools, required this.source});

  final PracticeTools tools;
  final AudioSource source;

  @override
  Widget build(BuildContext context) {
    final a = tools.audio;
    final s = source;
    final here = s.key == a.currentKey;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Tap(
              onTap: () => a.choose(s),
              radius: 8,
              color: here ? EncoreColors.fillRaised : Colors.transparent,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: s.take == null
                              ? EncoreColors.amber
                              : EncoreColors.rose,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          weight: here ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                    Text(
                      formatDuration(s.length),
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Where audio can't be changed, only its file can be shared.
          if (audioEditable || s.path != null)
            PopOut(
              end: true,
              width: 260,
              opener: (open, toggle) => Tooltip(
                message: context.l10n.audioMoreFor(s.name),
                child: SizedBox(
                  width: 36,
                  height: 44,
                  child: Tap(
                    onTap: toggle,
                    radius: 8,
                    color: open
                        ? EncoreColors.amber.withValues(alpha: 0.2)
                        : Colors.transparent,
                    child: Center(
                      child: AppIcon(
                        TablerIcons.dots,
                        size: 14,
                        color: open
                            ? EncoreColors.amber
                            : EncoreColors.textTertiary,
                      ),
                    ),
                  ),
                ),
              ),
              builder: (_, close) =>
                  SourceMenuPopOut(tools: tools, source: s, close: close),
            ),
        ],
      ),
    );
  }
}

/// Record a take, or the running time and Stop while recording.
class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.audio});

  final ScoreAudio audio;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final length = audio.recording;
    if (length == null) {
      return _PairButton(
        label: l10n.audioRecordTake,
        icon: const SizedBox.square(
          dimension: 12,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: EncoreColors.rose,
              shape: BoxShape.circle,
            ),
          ),
        ),
        onTap: audio.toggleRecording,
      );
    }
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: audio.toggleRecording,
        radius: 10,
        color: EncoreColors.rose,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: EncoreColors.ink,
                  borderRadius: BorderRadius.all(Radius.circular(2)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.audioRecordingStop(formatDuration(length)),
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w600,
                color: EncoreColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of the two equal buttons under the list: outlined, its icon
/// coloured.
class _PairButton extends StatelessWidget {
  const _PairButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.open = false,
  });

  final String label;
  final Widget icon;
  final VoidCallback onTap;
  final bool open;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Tap(
      onTap: onTap,
      radius: 10,
      color: open
          ? EncoreColors.amber.withValues(alpha: 0.12)
          : Colors.transparent,
      border: Border.all(
        color: open
            ? EncoreColors.amber.withValues(alpha: 0.6)
            : EncoreColors.border,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
