import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../practice/practice_tools.dart';
import 'toolbar_button.dart';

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
/// With a [label] it is a pill ("Practice"); a reading then takes the
/// label's place, sized so nothing beside it moves. Without one it keeps the
/// 40×40 footprint of the other icon buttons.
class PracticeButton extends StatelessWidget {
  const PracticeButton({
    required this.metronome,
    required this.active,
    required this.onTap,
    this.tools,
    this.label,
    this.filled = false,
    super.key,
  });

  final Metronome metronome;

  /// The reader's practice tools. Optional: without them the button only
  /// follows the metronome.
  final PracticeTools? tools;

  /// The practice popover is open.
  final bool active;
  final VoidCallback onTap;

  /// Shown on a pill when the bar has room.
  final String? label;

  /// Wears the soft fill of a place pill, labeled or not, to match the
  /// buttons beside it (see [ToolbarButton.filled]).
  final bool filled;

  static const size = 40.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: tools ?? metronome,
      builder: (context, _) {
        final face = _face(context.l10n);
        // Every running face has its own colour.
        final lit = face.color != _idle;
        final text = label;
        return Tooltip(
          message: face.tooltip,
          child: text != null
              ? ToolbarPill(
                  active: active,
                  lit: lit,
                  kind: filled ? ToolbarKind.place : ToolbarKind.action,
                  onTap: _open,
                  leading: face.text != null
                      ? _mark(face.mark, 6)
                      : _icon(face, active: active),
                  label: _label(text, face, lit: lit),
                )
              : SizedBox.square(
                  dimension: size,
                  child: Tap(
                    onTap: _open,
                    radius: 8,
                    color: toolbarFill(
                      active: active,
                      lit: lit,
                      pill: filled,
                    ),
                    border: toolbarBorder(active: active),
                    child: face.text != null
                        ? _reading(face)
                        : Center(child: _icon(face, active: active)),
                  ),
                ),
        );
      },
    );
  }

  static final _idle = EncoreColors.white(0.85);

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
        icon: tool.icon,
        text: null,
        mark: _Mark.none,
        color: _idle,
        tooltip: l10n.toolbarPracticeTools,
      );
    }
    return switch (tool) {
      PracticeTool.metronome => (
        icon: tool.icon,
        text: '${m.bpm}',
        mark: _Mark.beat,
        color: amber,
        tooltip: l10n.toolbarPracticeMetronome(m.bpm),
      ),
      PracticeTool.tuner => (
        icon: tool.icon,
        text: t!.heardNote,
        mark: _Mark.dot,
        color: amber,
        tooltip: l10n.toolbarPracticeTuner(t.heardNote),
      ),
      PracticeTool.tone => (
        icon: tool.icon,
        text: t!.toneName,
        mark: _Mark.dot,
        color: amber,
        tooltip: l10n.toolbarPracticeTone(t.toneName),
      ),
      PracticeTool.record => switch (t!.recording) {
        final length? => (
          icon: TablerIcons.player_record_filled,
          text: null,
          mark: _Mark.blink,
          color: EncoreColors.rose,
          tooltip: l10n.toolbarPracticeRecording(formatDuration(length)),
        ),
        null => (
          icon: TablerIcons.player_play_filled,
          text: null,
          mark: _Mark.none,
          color: amber,
          tooltip: l10n.toolbarPracticePlaying(t.playingTake?.name ?? ''),
        ),
      },
      PracticeTool.track => (
        icon: tool.icon,
        text: null,
        mark: _Mark.dot,
        color: amber,
        tooltip: l10n.toolbarPracticePlaying(t!.track.name ?? ''),
      ),
    };
  }

  /// The icon, blinking or with a dot at its corner when [face] says so.
  Widget _icon(_Face face, {required bool active}) {
    final glyph = AppIcon(
      face.icon,
      size: 16 * toolbarIconScale,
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

  /// The square's reading, with its mark at the top corner.
  Widget _reading(_Face face) {
    return Stack(
      children: [
        Center(
          child: Text(
            face.text!,
            maxLines: 1,
            style: EncoreText.sans(
              size: 12,
              weight: FontWeight.w600,
              color: face.color,
            ),
          ),
        ),
        PositionedDirectional(top: 6, end: 6, child: _mark(face.mark, 5)),
      ],
    );
  }

  /// The pill's text: [text], or the reading over it while a tool runs.
  Widget _label(String text, _Face face, {required bool lit}) {
    final reading = face.text;
    return Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [
        // Holds the label's width while the reading shows.
        Opacity(
          opacity: reading != null ? 0 : 1,
          child: Text(
            text,
            style: toolbarLabelStyle.copyWith(
              color: toolbarForeground(active: active, lit: lit),
            ),
          ),
        ),
        if (reading != null)
          Text(
            reading,
            maxLines: 1,
            style: toolbarLabelStyle.copyWith(
              fontWeight: FontWeight.w600,
              color: face.color,
            ),
          ),
      ],
    );
  }

  Widget _mark(_Mark mark, double size) => switch (mark) {
    _Mark.beat => _beat(size),
    _Mark.dot => _dot(size, 1),
    _Mark.blink || _Mark.none => const SizedBox.shrink(),
  };

  Widget _dot(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: EncoreColors.amber.withValues(alpha: alpha),
    ),
  );

  /// A dot that blinks on each beat, a size bigger on the downbeat.
  Widget _beat(double size) {
    final m = metronome;
    // Fade within the beat, never longer than 300 ms.
    final fade = math.min(300, 60000 ~/ m.bpm * 0.8).round();
    return TweenAnimationBuilder<double>(
      // A new key per beat restarts the blink.
      key: ValueKey(m.beatsCounted),
      tween: Tween(begin: 1, end: 0.25),
      duration: Duration(milliseconds: fade),
      builder: (context, t, _) => _dot(m.beat == 0 ? size + 1 : size, t),
    );
  }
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
