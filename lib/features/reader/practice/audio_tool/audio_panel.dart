import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/storage/pending_files.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../widgets/reader_segmented.dart';
import '../practice_tool_strip.dart';
import '../practice_tools.dart';
import 'audio_bar.dart';
import 'audio_deck.dart';
import 'audio_rows.dart';
import 'import_pop_out.dart';
import 'loop_page.dart';
import 'pop_out.dart';
import 'still_playing_row.dart';

/// The Audio tool, in two pages. Play has the player, a switch between
/// playing what's ticked together or one after another, and the score's
/// audio to tick. Loop is for practicing a passage ([LoopPage]). Under
/// both, Record (which leaves the audio playing) and Import audio.
class AudioPanel extends StatefulWidget {
  const AudioPanel({required this.tools, super.key});

  final PracticeTools tools;

  @override
  State<AudioPanel> createState() => _AudioPanelState();
}

class _AudioPanelState extends State<AudioPanel> {
  /// On the Loop page, rather than Play.
  bool _loop = false;

  PracticeTools get _tools => widget.tools;

  void _turnTo(int page) {
    setState(() => _loop = page == 1);
    // There to loop something: the next ten seconds, to begin with.
    if (_loop && !_tools.track.hasLoopPoints) _tools.track.loopFromHere();
  }

  /// Why [v] doesn't play.
  static String _failedNote(AppLocalizations l10n, AudioVoice v) =>
      PendingFiles.shared.contains(AudioLibrary.relative(v.path!))
      ? l10n.scorePdfArrivingTitle(v.name)
      : File(v.path!).existsSync()
      ? l10n.errorFileOther
      : l10n.errorFileMissing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final a = _tools.audio;
    final any = a.sources.isNotEmpty;
    // What the rest of the popover and the bar over it leave.
    final room = math.max(
      160.0,
      MediaQuery.sizeOf(context).height -
          250 -
          PracticeToolStrip.extraIn(context),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (any) ...[
          ReaderSegmented(
            height: 32,
            options: [
              (TablerIcons.player_play, l10n.audioPagePlay),
              (TablerIcons.repeat, l10n.audioLoop),
            ],
            selected: _loop ? 1 : 0,
            onSelect: _turnTo,
          ),
          const SizedBox(height: 8),
        ],
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: room),
            child: SingleChildScrollView(
              primary: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_tools.carried != null) ...[
                    StillPlayingRow(tools: _tools),
                    const SizedBox(height: 10),
                  ],
                  for (final note in {
                    if (a.micDenied) l10n.practiceRecorderMicDenied,
                    for (final v in _tools.track.failed) _failedNote(l10n, v),
                  })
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
                  if (any)
                    ..._page(l10n)
                  else
                    _empty(
                      audioEditable ? l10n.audioEmpty : l10n.practicePinEmpty,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (audioEditable) ...[const SizedBox(height: 8), _foot(l10n)],
      ],
    );
  }

  List<Widget> _page(AppLocalizations l10n) {
    final a = _tools.audio;
    final t = _tools.track;
    if (_loop && t.linked) return [LoopPage(tools: _tools)];
    return [
      if (t.linked)
        AudioDeck(
          tools: _tools,
          bar: AudioBar(track: t),
          children: [
            Row(
              spacing: 6,
              children: [
                Expanded(child: SpeedBox(track: t)),
                Expanded(child: PitchBox(track: t)),
                WhilePlayingButton(track: t),
              ],
            ),
          ],
        )
      else
        _empty(l10n.audioNothingTicked),
      const SizedBox(height: 8),
      ReaderSegmented(
        height: 32,
        options: [
          (null, l10n.audioTogether),
          (null, l10n.audioOneAfterAnother),
        ],
        selected: a.inOrder ? 1 : 0,
        onSelect: (i) => a.setInOrder(i == 1),
      ),
      const SizedBox(height: 4),
      AudioRows(tools: _tools),
    ];
  }

  Widget _empty(String says) => Padding(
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
          says,
          textAlign: TextAlign.center,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
      ],
    ),
  );

  Widget _foot(AppLocalizations l10n) => Row(
    spacing: 6,
    children: [
      // A recording would go with a score shared for a session (Ensemble).
      if ((_tools.audio.scoreId ?? 0) >= 0)
        Expanded(child: _RecordButton(audio: _tools.audio)),
      Expanded(
        child: PopOut(
          end: true,
          listenable: _tools.audio,
          opener: (open, toggle) => _FootButton(
            label: l10n.audioImport,
            icon: const AppIcon(
              TablerIcons.plus,
              size: 13,
              color: EncoreColors.amber,
            ),
            open: open,
            onTap: toggle,
          ),
          builder: (_, close) => ImportPopOut(tools: _tools, close: close),
        ),
      ),
    ],
  );
}

/// Record, or the running time and Stop while recording.
class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.audio});

  final ScoreAudio audio;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final length = audio.recording;
    if (length == null) {
      return _FootButton(
        label: l10n.audioRecord,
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

/// One of the two equal buttons at the bottom: outlined, its icon colored.
class _FootButton extends StatelessWidget {
  const _FootButton({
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
