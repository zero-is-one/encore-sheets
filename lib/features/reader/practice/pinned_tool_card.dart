import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'beat_lights.dart';
import 'beat_notes.dart';
import 'practice_tools.dart';
import 'tempo_mark.dart';
import 'tuner_panel.dart';

/// A practice tool cut down to what's worth watching while you play: its
/// reading, with a button to start and stop it. Tapping the reading opens
/// the whole tool. Notes shows the notes themselves.
class PinnedToolCard extends StatelessWidget {
  const PinnedToolCard({
    required this.tools,
    required this.tool,
    required this.notes,
    required this.onOpen,
    required this.onClose,
    super.key,
  });

  final PracticeTools tools;
  final PracticeTool tool;

  /// What the Notes card shows.
  final Widget notes;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  static const width = 156.0;

  /// Notes are words to read: wider, and scrolling past this height.
  static const notesWidth = 220.0;
  static const _notesHeight = 240.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      width: tool == PracticeTool.notes ? notesWidth : width,
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      child: ListenableBuilder(
        listenable: tools,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Tooltip(
                  message: l10n.practicePinMove,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.move,
                    child: SizedBox(
                      height: 28,
                      child: Center(
                        child: AppIcon(
                          TablerIcons.grip_vertical,
                          size: 14,
                          color: EncoreColors.iconFaint,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    tool.label(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ),
                RoundIconButton(
                  icon: TablerIcons.x,
                  tooltip: l10n.practiceUnpin,
                  background: Colors.transparent,
                  onTap: onClose,
                ),
              ],
            ),
            switch (tool) {
              PracticeTool.metronome => _metronome(l10n),
              PracticeTool.tuner => _tuner(l10n),
              PracticeTool.tone => _tone(l10n),
              PracticeTool.audio => _audio(l10n),
              PracticeTool.notes => _notes(l10n),
            },
          ],
        ),
      ),
    );
  }

  /// The reading, which opens the whole tool.
  Widget _reading(AppLocalizations l10n, List<Widget> children) => Tap(
    onTap: onOpen,
    radius: 10,
    tooltip: l10n.practicePinOpen,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: children),
    ),
  );

  Widget _big(String text, {Color? color}) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.display,
      weight: FontWeight.w600,
      height: 1.1,
      color: color,
    ),
  );

  Widget _small(String text, {Color? color}) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.caption,
      color: color ?? EncoreColors.textMuted,
    ),
  );

  Widget _button(
    IconData icon,
    String tooltip,
    VoidCallback? onTap, {
    bool small = false,
    bool lit = false,
  }) => RoundIconButton(
    icon: icon,
    tooltip: tooltip,
    size: small ? 32 : 40,
    iconSize: small ? 13 : 16,
    background: lit ? EncoreColors.amber : EncoreColors.fillRaised,
    foreground: lit ? EncoreColors.ink : Colors.white,
    onTap: onTap,
  );

  Widget _notes(AppLocalizations l10n) => Flexible(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: _notesHeight),
      child: SingleChildScrollView(
        // Not the page's scroll controller.
        primary: false,
        child: Tap(
          onTap: onOpen,
          radius: 10,
          tooltip: l10n.practicePinOpen,
          child: notes,
        ),
      ),
    ),
  );

  Widget _metronome(AppLocalizations l10n) {
    final m = tools.metronome;
    return Column(
      children: [
        _reading(l10n, [
          TempoMark(metronome: m, card: true),
          SizedBox(
            height: 14,
            child: Center(
              child: m.running
                  ? BeatParts(metronome: m)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 5,
                      children: [
                        Flexible(
                          child: _small(l10n.metronomeBpmTempo(m.tempoName)),
                        ),
                        if (m.subdivision > 1)
                          BeatNotes(
                            count: m.subdivision,
                            unit: m.unit,
                            height: 13,
                            color: EncoreColors.textSecondary,
                          ),
                      ],
                    ),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _button(
              TablerIcons.minus,
              l10n.metronomeSlower,
              () => m.setBpm(m.bpm - 1),
              small: true,
            ),
            _button(
              m.running ? TablerIcons.player_stop : TablerIcons.player_play,
              m.running ? l10n.metronomeStop : l10n.metronomeStart,
              m.toggle,
              lit: m.running,
            ),
            _button(
              TablerIcons.plus,
              l10n.metronomeFaster,
              () => m.setBpm(m.bpm + 1),
              small: true,
            ),
          ],
        ),
      ],
    );
  }

  Widget _tuner(AppLocalizations l10n) {
    final r = TunerReading.of(tools, l10n);
    return Column(
      children: [
        _reading(l10n, [
          _big(r.note, color: r.color),
          _small(
            tools.micDenied ? l10n.tunerMicDenied : r.says,
            color: r.color,
          ),
          const SizedBox(height: 6),
          TunerScale(cents: r.cents, idle: r.idle),
        ]),
        const SizedBox(height: 4),
        _button(
          tools.listening ? TablerIcons.player_stop : TablerIcons.microphone,
          tools.listening ? l10n.tunerStop : l10n.tunerStart,
          tools.toggleTuner,
          lit: tools.listening,
        ),
      ],
    );
  }

  Widget _tone(AppLocalizations l10n) {
    final on = tools.tonePlaying;
    return Column(
      children: [
        _reading(l10n, [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              spacing: 10,
              children: [
                for (final name in tools.toneNames)
                  _big(name, color: on ? EncoreColors.amber : null),
              ],
            ),
          ),
          if (tools.toneSounding case final note?)
            _small(l10n.tunerSounds(note)),
        ]),
        const SizedBox(height: 4),
        _button(
          on ? TablerIcons.player_stop : TablerIcons.player_play,
          on ? l10n.tunerStopTone : l10n.tunerPlayTone,
          tools.toggleTone,
          lit: on,
        ),
      ],
    );
  }

  Widget _audio(AppLocalizations l10n) {
    final audio = tools.audio;
    if (audio.recording case final length?) {
      final time = formatDuration(length);
      return Column(
        children: [
          _reading(l10n, [
            _big(time, color: EncoreColors.rose),
            _small(l10n.practicePinRecording),
          ]),
          const SizedBox(height: 4),
          _button(
            TablerIcons.player_stop,
            l10n.audioRecordingStop(time),
            audio.toggleRecording,
          ),
        ],
      );
    }
    final playing = tools.trackPlaying;
    final loaded = tools.playingName.isNotEmpty;
    return Column(
      children: [
        _reading(l10n, [
          _big(formatDuration((tools.carried ?? tools.track).position)),
          _small(loaded ? tools.playingName : l10n.practicePinEmpty),
        ]),
        const SizedBox(height: 4),
        _button(
          playing ? TablerIcons.player_pause : TablerIcons.player_play,
          l10n.audioPlayPause,
          loaded ? tools.toggleTrack : null,
          lit: playing,
        ),
      ],
    );
  }
}
