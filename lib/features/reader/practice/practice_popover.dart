import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'metronome_panel.dart';
import 'piano_panel.dart';
import 'practice_tools.dart';
import 'recorder_panel.dart';
import 'tuner_panel.dart';

/// The practice tools, as tiles in the popover.
enum PracticeTool {
  metronome('Metronome', TablerIcons.metronome),
  tuner('Tuner', TablerIcons.wave_sine),
  record('Record', TablerIcons.microphone),
  piano('Piano', TablerIcons.piano);

  const PracticeTool(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Popover from the toolbar's practice button: a 2×2 grid of live tiles
/// (each showing its tool's state, amber while it's running); tapping one
/// fills the popover with that tool, with a back arrow to the grid.
class PracticePopover extends StatefulWidget {
  const PracticePopover({required this.tools, super.key});

  final PracticeTools tools;

  @override
  State<PracticePopover> createState() => _PracticePopoverState();
}

class _PracticePopoverState extends State<PracticePopover> {
  PracticeTool? _open;

  @override
  Widget build(BuildContext context) {
    return FrostedPanel(
      width: 320,
      padding: const EdgeInsets.all(12),
      child: ListenableBuilder(
        listenable: widget.tools,
        builder: (context, _) => _open == null ? _grid() : _tool(_open!),
      ),
    );
  }

  Widget _grid() {
    final t = widget.tools;
    final recording = t.recording;
    Widget tile(PracticeTool tool, String value, String status, bool live) =>
        _Tile(
          tool: tool,
          value: value,
          status: status,
          live: live,
          onTap: () => setState(() => _open = tool),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text(
            'PRACTICE',
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
        ),
        Row(
          spacing: 8,
          children: [
            tile(
              PracticeTool.metronome,
              '${t.metronome.bpm} BPM',
              '${t.metronome.running ? t.metronome.mode.label : 'Off'} · '
                  '${t.metronome.beatsPerBar} beats',
              t.metronome.running,
            ),
            tile(
              PracticeTool.tuner,
              t.tonePlaying
                  ? 'Tone ${t.toneName}'
                  : '${t.heardNote} ${t.referencePitch}',
              t.tonePlaying
                  ? 'Playing · ${t.toneHz.toStringAsFixed(0)} Hz'
                  : t.toneMode
                  ? 'Tone ready'
                  : 'Tap to listen',
              t.tonePlaying,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: [
            tile(
              PracticeTool.record,
              recording == null ? 'Record' : formatDuration(recording),
              recording == null ? '${t.takes.length} takes' : 'Recording',
              recording != null,
            ),
            tile(
              PracticeTool.piano,
              'Piano',
              t.lastNote == null ? 'Tap to play a note' : 'Last: ${t.lastNote}',
              false,
            ),
          ],
        ),
      ],
    );
  }

  Widget _tool(PracticeTool tool) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          SizedBox.square(
            dimension: 32,
            child: Tap(
              onTap: () => setState(() => _open = null),
              radius: 16,
              child: Center(
                child: AppIcon(
                  TablerIcons.arrow_left,
                  size: 14,
                  color: EncoreColors.white(0.8),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          AppIcon(tool.icon, size: 13, color: EncoreColors.white(0.6)),
          const SizedBox(width: 6),
          Text(
            tool.label,
            style: EncoreText.sans(size: 13.5, weight: FontWeight.w600),
          ),
        ],
      ),
      const SizedBox(height: 10),
      switch (tool) {
        PracticeTool.metronome => MetronomePanel(
          metronome: widget.tools.metronome,
        ),
        PracticeTool.tuner => TunerPanel(tools: widget.tools),
        PracticeTool.record => RecorderPanel(tools: widget.tools),
        PracticeTool.piano => PianoPanel(tools: widget.tools),
      },
    ],
  );
}

/// One tool's tile: icon, current value and status; amber while running.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.tool,
    required this.value,
    required this.status,
    required this.live,
    required this.onTap,
  });

  final PracticeTool tool;
  final String value;
  final String status;
  final bool live;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const amber = EncoreColors.amber;
    return Expanded(
      child: Tap(
        onTap: onTap,
        radius: 12,
        color: live ? amber.withValues(alpha: 0.14) : EncoreColors.white(0.05),
        border: Border.all(
          color: live ? amber.withValues(alpha: 0.6) : EncoreColors.white(0.08),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIcon(
                tool.icon,
                size: 15,
                color: live ? amber : EncoreColors.white(0.7),
              ),
              const SizedBox(height: 10),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 16,
                  weight: FontWeight.w600,
                  color: live ? amber : Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 11,
                  color: EncoreColors.white(0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
