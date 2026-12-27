import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../practice/beat_dot.dart';
import '../practice/beat_notes.dart';
import '../practice/practice_tools.dart';
import 'top_bar_button.dart';

/// How the button marks a running tool.
enum _Mark {
  none,

  /// A dot that blinks on each beat (the metronome).
  beat,

  /// A steady dot (the tuner, the tone, the track).
  dot,

  /// The icon itself blinks (recording).
  blink,
}

/// What the button shows: an icon, or a short reading ([text]) in its
/// place, marked as running.
typedef _Face = ({
  IconData icon,
  String? text,
  _Mark mark,
  Color color,
  String tooltip,
});

/// The top bar's Practice button. It shows the practice tool picked in the
/// popover's rail, or the running one (see [PracticeTools.shown]), lit
/// amber while it runs:
/// - metronome: the tempo ("108"), with a dot that blinks on each beat;
/// - tuner: the note heard, with a dot;
/// - tone: the tone playing ("A4"), with a dot;
/// - recorder: a blinking red record icon while recording, a play icon
///   while a take plays;
/// - track: its icon, with a dot while it plays.
/// Opening the popover goes to the tool shown.
///
/// A reading takes the icon's place, so the button never changes size.
class PracticeButton extends StatelessWidget {
  const PracticeButton({
    required this.metronome,
    required this.active,
    required this.onTap,
    this.tools,
    this.width = 48,
    super.key,
  });

  final Metronome metronome;

  /// The reader's practice tools. Optional: without them the button only
  /// follows the metronome.
  final PracticeTools? tools;

  /// The practice popover is open.
  final bool active;
  final VoidCallback onTap;

  /// See [TopBarButton.width].
  final double width;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: tools ?? metronome,
      builder: (context, _) {
        final face = _face(context.l10n);
        return TopBarButton(
          width: width,
          tooltip: face.tooltip,
          active: active,
          onTap: _open,
          child: face.text != null
              ? _reading(face)
              : _icon(face, active: active),
        );
      },
    );
  }

  static Color get _idle => EncoreColors.textPrimary;

  /// Opens the popover on the tool shown (a running one over an idle
  /// pick), or closes it.
  void _open() {
    if (tools case final t? when !active) t.select(t.shown);
    onTap();
  }

  _Face _face(AppLocalizations l10n) {
    final t = tools;
    final m = metronome;
    final tool = t?.shown ?? PracticeTool.metronome;
    final running = t?.isRunning(tool) ?? m.running;
    const amber = EncoreColors.amber;
    if (!running) {
      return (
        icon: tool.barIcon,
        text: null,
        mark: _Mark.none,
        color: _idle,
        tooltip: l10n.toolbarPracticeTools,
      );
    }
    return switch (tool) {
      // Notes never run.
      PracticeTool.notes => (
        icon: tool.barIcon,
        text: null,
        mark: _Mark.none,
        color: _idle,
        tooltip: l10n.toolbarPracticeTools,
      ),
      PracticeTool.metronome => (
        icon: tool.barIcon,
        text: '${m.bpm}',
        mark: _Mark.beat,
        color: amber,
        tooltip: m.unit == BeatUnit.quarter
            ? l10n.toolbarPracticeMetronome(m.bpm)
            : l10n.toolbarPracticeTempo(m.unit.mark(m.bpm)),
      ),
      PracticeTool.tuner => (
        icon: tool.barIcon,
        text: t!.heardNote,
        mark: _Mark.dot,
        color: amber,
        tooltip: l10n.toolbarPracticeTuner(t.heardNote),
      ),
      PracticeTool.tone => (
        icon: tool.barIcon,
        text: t!.toneName,
        mark: _Mark.dot,
        color: amber,
        tooltip: l10n.toolbarPracticeTone(t.toneNames.join(' + ')),
      ),
      PracticeTool.audio => switch (t!.audio.recording) {
        final length? => (
          icon: TablerIcons.player_record_filled,
          text: null,
          mark: _Mark.blink,
          color: EncoreColors.rose,
          tooltip: l10n.toolbarPracticeRecording(formatDuration(length)),
        ),
        null => (
          icon: tool.barIcon,
          text: null,
          mark: _Mark.dot,
          color: amber,
          tooltip: l10n.toolbarPracticePlaying(t.playingName),
        ),
      },
    };
  }

  /// The icon, blinking or with a dot at its corner when [face] says so.
  Widget _icon(_Face face, {required bool active}) {
    final glyph = AppIcon(
      face.icon,
      size: TopBarButton.iconSize,
      color: active && face.color == _idle ? EncoreColors.amber : face.color,
    );
    return switch (face.mark) {
      _Mark.blink => _Blink(child: glyph),
      _Mark.dot || _Mark.beat => Stack(
        clipBehavior: Clip.none,
        children: [
          glyph,
          PositionedDirectional(top: -3, end: -4, child: _mark(face.mark, 5)),
        ],
      ),
      _Mark.none => glyph,
    };
  }

  /// The reading in the icon's place, its mark at the corner. A tempo that
  /// isn't in quarters has its beat's note in front.
  Widget _reading(_Face face) {
    final unit = metronome.unit;
    final noted = face.mark == _Mark.beat && unit != BeatUnit.quarter;
    final text = Text(
      face.text!,
      maxLines: 1,
      style: EncoreText.sans(
        size: noted ? TextSize.subhead : TextSize.title,
        weight: FontWeight.w600,
        height: 1,
        color: face.color,
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (noted)
          Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.ltr,
            spacing: 3,
            children: [
              BeatNotes(count: 1, unit: unit, height: 15, color: face.color),
              text,
            ],
          )
        else
          text,
        PositionedDirectional(top: -2, end: -7, child: _mark(face.mark, 5)),
      ],
    );
  }

  Widget _mark(_Mark mark, double size) => switch (mark) {
    _Mark.beat => BeatDot(metronome: metronome, size: size),
    _Mark.dot => _dot(size),
    _Mark.blink || _Mark.none => const SizedBox.shrink(),
  };

  Widget _dot(double size) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: EncoreColors.amber,
    ),
  );
}

/// Fades [child] in and out, once a second (the recording light).
class _Blink extends StatefulWidget {
  const _Blink({required this.child});

  final Widget child;

  @override
  State<_Blink> createState() => _BlinkState();
}

class _BlinkState extends State<_Blink> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween<double>(begin: 1, end: 0.25).animate(_c),
    child: widget.child,
  );
}
