import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/kept_popover.dart';
import 'metronome_panel.dart';
import 'practice_tools.dart';
import 'recorder_panel.dart';
import 'tone_panel.dart';
import 'track_panel.dart';
import 'tuner_panel.dart';

/// Popover from the toolbar's Practice button. It opens on the tool the
/// button shows ([PracticeTools.selected]); an icon rail on the left
/// switches tools (and the button with them), with an amber dot on any
/// other tool that's running.
class PracticePopover extends StatefulWidget {
  const PracticePopover({required this.tools, super.key});

  final PracticeTools tools;

  @override
  State<PracticePopover> createState() => _PracticePopoverState();
}

class _PracticePopoverState extends State<PracticePopover> with ReopenAware {
  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void reopened() => _prepare();

  /// Get the click ready while you set the tempo, so Start sounds at once.
  void _prepare() {
    unawaited(widget.tools.metronome.prepare());
    unawaited(widget.tools.prepareTone());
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
          selected: tool == widget.tools.selected,
          running: widget.tools.isRunning(tool),
          onTap: () => widget.tools.select(tool),
        ),
    ],
  );

  Widget _panel() {
    final t = widget.tools;
    final tool = t.selected;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            tool.label(context.l10n).toUpperCase(),
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
        ),
        switch (tool) {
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
