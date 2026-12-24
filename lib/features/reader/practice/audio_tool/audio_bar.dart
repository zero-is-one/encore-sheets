import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../audio/wave_shapes.dart';
import '../practice_tools.dart';
import 'slidable.dart';
import 'sound_painter.dart';

/// "0:36.5" for a loop's start or end.
String formatTenths(Duration d) =>
    '${formatDuration(d)}.${d.inMilliseconds % 1000 ~/ 100}';

/// Everything that plays on one line, a block for each audio when they
/// follow each other, with the play head and the loop, whose ends drag. Tap
/// to play from there. The thin one scrubs when dragged along; the [tall]
/// one shows the sound, and dragging across it loops that part. [view] is
/// the stretch shown, if not all.
class AudioBar extends StatefulWidget {
  const AudioBar({
    required this.track,
    this.tall = false,
    this.view,
    super.key,
  });

  final AudioTrack track;
  final bool tall;
  final TimeSpan? view;

  @override
  State<AudioBar> createState() => _AudioBarState();
}

class _AudioBarState extends State<AudioBar> {
  /// Room at both ends for the loop's handles.
  static const _inset = 14.0;

  /// The loop while it's being dragged out or an end moved.
  TimeSpan? _draft;

  /// Where a new loop is dragged from.
  Duration? _from;

  /// From the finger on the screen to the loop's end it drags on the bar.
  double _grab = 0;

  AudioTrack get _t => widget.track;

  TimeSpan get _view => widget.view ?? (from: Duration.zero, to: _t.length);

  /// The loop's ends land on half seconds, closer when zoomed in.
  Duration _snap(Duration d) {
    final step = widget.view == null ? 500 : 100;
    return Duration(milliseconds: (d.inMilliseconds / step).round() * step);
  }

  double _x(Duration t, double width) {
    final v = _view;
    final all = (v.to - v.from).inMicroseconds;
    if (all <= 0) return _inset;
    return _inset + (width - 2 * _inset) * (t - v.from).inMicroseconds / all;
  }

  Duration _at(double x, double width) {
    final v = _view;
    final share = (x - _inset) / math.max(1, width - 2 * _inset);
    return v.from + (v.to - v.from) * share.clamp(0.0, 1.0);
  }

  /// [d] steps of five seconds from the play head.
  Duration _far(int d) {
    final to = _t.position + const Duration(seconds: 5) * d;
    return to < Duration.zero
        ? Duration.zero
        : to > _t.length
        ? _t.length
        : to;
  }

  void _select(double x, double width) {
    final (a, b) = (_from!, _at(x, width));
    setState(() => _draft = a < b ? (from: a, to: b) : (from: b, to: a));
  }

  void _selected() {
    if (_draft case final d?) _t.makeLoop(_snap(d.from), _snap(d.to));
    _unselect();
  }

  void _unselect() => setState(() => _draft = _from = null);

  /// Moves the loop's start or end to [to], for now.
  void _drag(Duration to, {required bool start}) {
    const least = AudioTrack.minLoop;
    final (a, b) = (_t.loopA!, _t.loopB!);
    final at = _snap(to);
    setState(
      () => _draft = start
          ? (from: at > b - least ? b - least : at, to: b)
          : (from: a, to: at < a + least ? a + least : at),
    );
  }

  /// The end is where it should be. The loop is heard from its start, or
  /// after moving the end from just before that, so the jump back is heard.
  void _dropped({required bool start}) {
    final d = _draft;
    if (d == null) return;
    setState(() => _draft = null);
    if (start) {
      _t
        ..setLoopStart(d.from)
        ..seek(_t.loopA!);
    } else {
      _t.setLoopEnd(d.to);
      final near = _t.loopB! - const Duration(seconds: 2);
      _t.seek(near < _t.loopA! ? _t.loopA! : near);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Time isn't mirrored in RTL.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: widget.tall ? 68 : 28,
        child: LayoutBuilder(
          builder: (context, box) => _build(context.l10n, box.maxWidth),
        ),
      ),
    );
  }

  Widget _build(AppLocalizations l10n, double w) {
    final a = _draft?.from ?? _t.loopA;
    final b = _draft?.to ?? _t.loopB;
    final loop = a == null || b == null || b <= a ? null : (from: a, to: b);
    final head = _x(_t.position, w);
    bool shows(double x) => x > _inset - 1 && x < w - _inset + 1;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Slidable(
            label: l10n.audioBar,
            said: (d) => formatDuration(_far(d)),
            onStep: (d) => _t.seek(_far(d)),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // A loop begins where the finger went down.
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: (e) => _t.seek(_at(e.localPosition.dx, w)),
              onHorizontalDragStart: (e) {
                final at = _at(e.localPosition.dx, w);
                widget.tall ? _from = at : _t.seek(at);
              },
              onHorizontalDragUpdate: (e) => widget.tall
                  ? _select(e.localPosition.dx, w)
                  : _t.seek(_at(e.localPosition.dx, w)),
              onHorizontalDragEnd: widget.tall ? (_) => _selected() : null,
              onHorizontalDragCancel: widget.tall ? _unselect : null,
              child: _sound(w, loop),
            ),
          ),
        ),
        // Not while a new one is dragged out.
        if (loop != null && _from == null && _t.hasLoopPoints) ...[
          if (shows(_x(loop.from, w))) _handle(l10n, w, loop.from, start: true),
          if (shows(_x(loop.to, w))) _handle(l10n, w, loop.to, start: false),
        ],
        if (shows(head))
          Positioned(
            left: head - 1,
            top: -3,
            bottom: -3,
            width: 2,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(1)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _handle(
    AppLocalizations l10n,
    double w,
    Duration at, {
    required bool start,
  }) {
    const step = Duration(milliseconds: 500);
    final x = _x(at, w);
    return Positioned(
      key: ValueKey(start),
      left: start ? x - _Handle.width : x,
      top: 0,
      bottom: 0,
      width: _Handle.width,
      child: Slidable(
        label: start ? l10n.audioLoopStart : l10n.audioLoopEnd,
        said: (d) {
          final to = at + step * d;
          return formatTenths(to < Duration.zero ? Duration.zero : to);
        },
        onStep: (d) => start
            ? _t.setLoopStart(_t.loopA! + step * d)
            : _t.setLoopEnd(_t.loopB! + step * d),
        child: _Handle(
          start: start,
          lit: _t.loopOn,
          onGrab: (finger) => _grab = x - finger,
          onDrag: (finger) => _drag(_at(finger + _grab, w), start: start),
          onDrop: () => _dropped(start: start),
        ),
      ),
    );
  }

  Widget _sound(double w, TimeSpan? loop) {
    final steps = _t.steps;
    final lit = _from != null || _t.loopOn;
    double x(Duration t) => _x(t, w).clamp(_inset, w - _inset);
    return Stack(
      children: [
        if (steps.length == 1)
          _block(_inset, w - _inset, fill: EncoreColors.fillRaised)
        else
          for (final s in steps)
            _block(
              x(s.at),
              x(s.end) - 1,
              fill: s == _t.now
                  ? EncoreColors.fillStrong
                  : EncoreColors.fillRaised,
              name: s.voices.first.name,
            ),
        if (loop != null)
          _block(
            x(loop.from),
            x(loop.to),
            fill: EncoreColors.amber.withValues(alpha: lit ? 0.3 : 0.12),
          ),
        if (widget.tall)
          Positioned.fill(
            left: _inset,
            right: _inset,
            child: RepaintBoundary(
              child: ListenableBuilder(
                listenable: WaveShapes.shared,
                builder: (context, _) => CustomPaint(
                  painter: SoundPainter(
                    steps: steps,
                    view: _view,
                    loop: lit ? loop : null,
                    shapeOf: (v) => WaveShapes.shared.of(v.path, v.length),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _block(double from, double to, {required Color fill, String? name}) =>
      Positioned(
        left: from,
        width: math.max(0, to - from),
        top: 0,
        bottom: 0,
        child: Container(
          alignment: widget.tall ? Alignment.topLeft : Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(5),
          ),
          child: name == null || to - from < 24
              ? null
              : Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textSecondary,
                  ),
                ),
        ),
      );
}

/// An end of the loop, to drag. It stands outside the loop, so the two
/// never cover each other.
class _Handle extends StatelessWidget {
  const _Handle({
    required this.start,
    required this.lit,
    required this.onGrab,
    required this.onDrag,
    required this.onDrop,
  });

  static const width = 28.0;

  final bool start;
  final bool lit;

  /// Where the finger is on the screen.
  final ValueChanged<double> onGrab;
  final ValueChanged<double> onDrag;
  final VoidCallback onDrop;

  @override
  Widget build(BuildContext context) {
    const round = Radius.circular(5);
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (e) => onGrab(e.globalPosition.dx),
        onHorizontalDragUpdate: (e) => onDrag(e.globalPosition.dx),
        onHorizontalDragEnd: (_) => onDrop(),
        onHorizontalDragCancel: onDrop,
        // A tap on it isn't one on the sound.
        onTap: () {},
        excludeFromSemantics: true,
        child: Align(
          alignment: start ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 11,
            decoration: BoxDecoration(
              color: lit ? EncoreColors.amber : EncoreColors.textMuted,
              borderRadius: start
                  ? const BorderRadius.horizontal(left: round)
                  : const BorderRadius.horizontal(right: round),
            ),
            child: const Center(
              child: SizedBox(
                width: 2,
                height: 12,
                child: ColoredBox(color: EncoreColors.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
