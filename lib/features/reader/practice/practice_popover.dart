import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/kept_popover.dart';
import 'audio_tool/audio_panel.dart';
import 'metronome_panel.dart';
import 'pinned_tools.dart';
import 'practice_tool_strip.dart';
import 'practice_tools.dart';
import 'tone_panel.dart';
import 'tuner_panel.dart';

/// Popover from the toolbar's Practice button. It opens on the tool the
/// button shows ([PracticeTools.selected]); an icon rail on the left
/// switches tools (and the button with them), with an amber dot on any
/// other tool that's running. A pin keeps the tool on the page as a small
/// card, beside any others there ([PinnedTools]). In a short window the
/// open tool scrolls. On a phone held upright the icons run along the top
/// instead ([PracticeToolStrip]).
class PracticePopover extends StatefulWidget {
  const PracticePopover({
    required this.tools,
    required this.notes,
    this.onPinned,
    super.key,
  });

  static const _width = 384.0;

  /// Narrower on a phone, to stay on the screen.
  static double widthIn(BuildContext context) =>
      math.min(_width, MediaQuery.sizeOf(context).width - 24);

  /// How far from the end edge it hangs: under its button, or as near to it
  /// as the screen's width leaves room for.
  static double endIn(BuildContext context) =>
      math.min(54, MediaQuery.sizeOf(context).width - widthIn(context) - 12);

  final PracticeTools tools;

  /// The Notes tool's panel: it needs the score's marks and open page.
  final Widget notes;

  /// Called once a tool was pinned to the page.
  final VoidCallback? onPinned;

  @override
  State<PracticePopover> createState() => _PracticePopoverState();
}

class _PracticePopoverState extends State<PracticePopover> with ReopenAware {
  /// Keeps the open tool as it is when the phone is turned.
  final _toolKey = GlobalKey();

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
      width: PracticePopover.widthIn(context),
      padding: const EdgeInsets.all(12),
      child: ListenableBuilder(
        listenable: widget.tools,
        // No IntrinsicHeight: the tuner sizes itself with
        // LayoutBuilder, which can't report intrinsic sizes.
        builder: (context, _) => PhoneScreen.upright(context)
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PracticeToolStrip(
                    tools: widget.tools,
                    pin: _pin(widget.tools.selected),
                  ),
                  Flexible(child: _tool()),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    margin: const EdgeInsetsDirectional.only(end: 10),
                    decoration: BoxDecoration(
                      border: BorderDirectional(
                        end: BorderSide(color: EncoreColors.divider),
                      ),
                    ),
                    child: SingleChildScrollView(
                      primary: false,
                      child: _rail(),
                    ),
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
        PracticeToolButton(
          tool: tool,
          selected: tool == widget.tools.selected,
          running: widget.tools.isRunning(tool),
          onTap: () => widget.tools.select(tool),
        ),
    ],
  );

  Widget _pin(PracticeTool tool) => ListenableBuilder(
    listenable: PinnedTools.shared,
    builder: (context, _) {
      final on = PinnedTools.shared.has(tool);
      return RoundIconButton(
        icon: on ? TablerIcons.pinned_filled : TablerIcons.pin,
        tooltip: on ? context.l10n.practiceUnpin : context.l10n.practicePin,
        size: 32,
        iconSize: 15,
        background: Colors.transparent,
        foreground: on ? EncoreColors.amber : EncoreColors.textSecondary,
        onTap: () {
          PinnedTools.shared.toggle(tool);
          if (!on) widget.onPinned?.call();
        },
      );
    },
  );

  /// The open tool under its name and pin.
  Widget _panel() {
    final tool = widget.tools.selected;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  tool.label(context.l10n).toUpperCase(),
                  style: EncoreText.label(),
                ),
              ),
              _pin(tool),
            ],
          ),
        ),
        Flexible(child: _tool()),
      ],
    );
  }

  Widget _tool() {
    final t = widget.tools;
    return KeyedSubtree(
      key: _toolKey,
      child: switch (t.selected) {
        PracticeTool.metronome => MetronomePanel(metronome: t.metronome),
        PracticeTool.tuner => SingleChildScrollView(
          primary: false,
          child: TunerPanel(tools: t),
        ),
        PracticeTool.tone => TonePanel(tools: t),
        PracticeTool.audio => AudioPanel(tools: t),
        PracticeTool.notes => widget.notes,
      },
    );
  }
}
