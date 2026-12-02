import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'metronome_panel.dart';
import 'practice_tools.dart';
import 'recorder_panel.dart';
import 'tone_panel.dart';
import 'track_panel.dart';
import 'tuner_panel.dart';

/// The practice tools, in rail order.
enum PracticeTool {
  metronome(TablerIcons.metronome),
  tuner(TablerIcons.gauge),
  tone(TablerIcons.wave_sine),
  record(TablerIcons.microphone),
  track(TablerIcons.headphones);

  const PracticeTool(this.icon);
  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    metronome => l10n.practiceToolMetronome,
    tuner => l10n.practiceToolTuner,
    tone => l10n.practiceToolTone,
    record => l10n.practiceToolRecord,
    track => l10n.practiceToolTrack,
  };
}

/// Popover from the toolbar's metronome button. It opens on the metronome;
/// an icon rail on the left switches tools, with an amber dot on any other
/// tool that's running (the metronome, a reference tone, a recording, or
/// the linked track).
class PracticePopover extends StatefulWidget {
  const PracticePopover({required this.tools, super.key});

  final PracticeTools tools;

  @override
  State<PracticePopover> createState() => _PracticePopoverState();
}

class _PracticePopoverState extends State<PracticePopover> {
  PracticeTool _tool = PracticeTool.metronome;

  @override
  void initState() {
    super.initState();
    // Get the click ready while you set the tempo, so Start sounds at once.
    unawaited(widget.tools.metronome.prepare());
    unawaited(widget.tools.prepareTone());
  }

  bool _running(PracticeTool tool) {
    final t = widget.tools;
    return switch (tool) {
      PracticeTool.metronome => t.metronome.running,
      // Listens only while shown.
      PracticeTool.tuner => false,
      PracticeTool.tone => t.tonePlaying,
      PracticeTool.record => t.recording != null,
      PracticeTool.track => t.track.playing,
    };
  }

  @override
  Widget build(BuildContext context) {
    return FrostedPanel(
      width: 384,
      padding: const EdgeInsets.all(12),
      child: ListenableBuilder(
        listenable: widget.tools,
        // No IntrinsicHeight: the tuner sizes itself with
        // LayoutBuilder, which can't report intrinsic sizes.
        builder: (context, _) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsetsDirectional.only(end: 10),
              margin: const EdgeInsetsDirectional.only(end: 10),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  end: BorderSide(color: EncoreColors.white(0.08)),
                ),
              ),
              child: _rail(),
            ),
            Expanded(child: _panel()),
          ],
        ),
      ),
    );
  }

  Widget _rail() => Column(
    spacing: 6,
    children: [
      for (final tool in PracticeTool.values)
        _RailButton(
          tool: tool,
          selected: tool == _tool,
          running: _running(tool),
          onTap: () => setState(() => _tool = tool),
        ),
    ],
  );

  Widget _panel() {
    final t = widget.tools;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            _tool.label(context.l10n).toUpperCase(),
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
        ),
        switch (_tool) {
          PracticeTool.metronome => MetronomePanel(metronome: t.metronome),
          PracticeTool.tuner => TunerPanel(tools: t),
          PracticeTool.tone => TonePanel(tools: t),
          PracticeTool.record => RecorderPanel(tools: t),
          PracticeTool.track => TrackPanel(tools: t),
        },
      ],
    );
  }
}

/// One tool in the rail: amber when selected, with an amber dot while it
/// runs in the background.
class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.tool,
    required this.selected,
    required this.running,
    required this.onTap,
  });

  final PracticeTool tool;
  final bool selected;
  final bool running;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const amber = EncoreColors.amber;
    return SizedBox.square(
      dimension: 40,
      child: Stack(
        children: [
          Positioned.fill(
            child: Tap(
              onTap: onTap,
              radius: 10,
              color: selected
                  ? amber.withValues(alpha: 0.16)
                  : Colors.transparent,
              child: Center(
                child: AppIcon(
                  tool.icon,
                  size: 16,
                  color: selected ? amber : EncoreColors.white(0.7),
                ),
              ),
            ),
          ),
          if (running && !selected)
            const PositionedDirectional(
              top: 5,
              end: 5,
              child: SizedBox.square(
                dimension: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: amber,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
