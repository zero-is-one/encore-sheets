import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../practice/beat_dot.dart';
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
/// label's place, sized so nothing beside it moves. [stacked], the label sits
/// under the icon and a reading takes the icon's place. Without one it keeps
/// the 40×40 footprint of the other icon buttons.
class PracticeButton extends StatelessWidget {
  const PracticeButton({
    required this.metronome,
    required this.active,
    required this.onTap,
    this.tools,
    this.label,
    this.stacked = false,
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

  /// Puts [label] under the icon (see [ToolbarButton.stacked]).
  final bool stacked;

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
          child: text != null && stacked
              ? ToolbarStack(
                  active: active,
                  lit: lit,
                  instant: true,
                  onTap: _open,
                  leading: face.text != null
                      ? _stackedReading(face)
                      : _icon(face, active: active),
                  label: text,
                )
              : text != null
              ? ToolbarPill(
                  active: active,
                  lit: lit,
                  kind: filled ? ToolbarKind.place : ToolbarKind.action,
                  instant: true,
                  onTap: _open,
                  leading: face.text != null
                      ? _mark(face.mark, 6)
                      : _icon(face, active: active),
                  label: _label(text, face, lit: lit),
                )
              : SizedBox.square(
                  dimension: size,
                  child: toolbarSurface(
                    instant: true,
                    onTap: _open,
                    color: toolbarFill(active: active, lit: lit, pill: filled),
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
        icon: tool.icon,
        text: null,
        mark: _Mark.none,
        color: _idle,
        tooltip: l10n.toolbarPracticeTools,
      );
    }
    return switch (tool) {
      // Notes never run.
      PracticeTool.notes => (
        icon: tool.icon,
        text: null,
        mark: _Mark.none,
        color: _idle,
        tooltip: l10n.toolbarPracticeTools,
      ),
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
          icon: tool.icon,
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
              size: TextSize.footnote,
              weight: FontWeight.w600,
              color: face.color,
            ),
          ),
        ),
        PositionedDirectional(top: 6, end: 6, child: _mark(face.mark, 5)),
      ],
    );
  }

  /// The reading in the icon's place over the name, its mark at the corner.
  Widget _stackedReading(_Face face) => Stack(
    clipBehavior: Clip.none,
    children: [
      Text(
        face.text!,
        maxLines: 1,
        style: EncoreText.sans(
          size: TextSize.callout,
          weight: FontWeight.w600,
          height: 1,
          color: face.color,
        ),
      ),
      PositionedDirectional(top: -2, end: -7, child: _mark(face.mark, 5)),
    ],
  );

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
