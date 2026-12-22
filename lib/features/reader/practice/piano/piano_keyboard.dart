import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import 'piano_controller.dart';
import 'piano_keys.dart';
import 'piano_touches.dart';

/// The keys. Every finger (or the mouse) plays the key it's on, and
/// sliding across the keys plays each one it reaches. A scroll wheel or
/// trackpad slides the keyboard sideways.
class PianoKeyboard extends StatefulWidget {
  const PianoKeyboard({required this.piano, super.key});

  final PianoController piano;

  /// Height of the strip of note names under the keys.
  static const labelStrip = 22.0;

  @override
  State<PianoKeyboard> createState() => _PianoKeyboardState();
}

class _PianoKeyboardState extends State<PianoKeyboard> {
  late final _touches = PianoTouches(
    onDown: widget.piano.noteOn,
    onUp: widget.piano.noteOff,
  );

  PianoLayout? _layout;

  @override
  void dispose() {
    _touches.cancelAll();
    super.dispose();
  }

  int? _keyAt(Offset p) => _layout?.keyAt(p);

  (int, int)? _inView;

  /// Gets the sound of the keys in view ready, before they're pressed.
  void _prepare(PianoLayout layout, double width) {
    final from = layout.first.floor().clamp(0, PianoKeys.whiteCount - 1);
    final to = (layout.first + width / layout.keyWidth).ceil().clamp(
      from,
      PianoKeys.whiteCount - 1,
    );
    final range = (PianoKeys.whiteMidi(from), PianoKeys.whiteMidi(to));
    if (range == _inView) return;
    _inView = range;
    widget.piano.prepare(range.$1, range.$2);
  }

  void _scrolled(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final p = widget.piano;
    final d = e.scrollDelta.dx.abs() > e.scrollDelta.dy.abs()
        ? e.scrollDelta.dx
        : e.scrollDelta.dy;
    // From the first key showing, and no further than the last keys, so
    // scrolling back moves the keys at once.
    final visible = context.size!.width / p.keyWidth;
    final first = PianoLayout.clampFirst(p.first, visible);
    p.setFirst(PianoLayout.clampFirst(first + d / p.keyWidth, visible));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.piano;
    // A keyboard runs low to high from the left in every language.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, box) {
          final strip = p.labels ? PianoKeyboard.labelStrip : 0.0;
          final keys = box.maxHeight - strip;
          final layout = _layout = PianoLayout(
            keyWidth: p.keyWidth,
            height: box.maxHeight,
            blackDepth: keys * 0.62,
            first: PianoLayout.clampFirst(p.first, box.maxWidth / p.keyWidth),
          );
          _prepare(layout, box.maxWidth);
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) =>
                _touches.down(e.pointer, _keyAt(e.localPosition)),
            onPointerMove: (e) =>
                _touches.move(e.pointer, _keyAt(e.localPosition)),
            onPointerUp: (e) => _touches.up(e.pointer),
            onPointerCancel: (e) => _touches.up(e.pointer),
            onPointerSignal: _scrolled,
            child: CustomPaint(
              size: Size(box.maxWidth, box.maxHeight),
              painter: _KeysPainter(
                layout: layout,
                keysHeight: keys,
                labels: p.labels,
                held: {...p.held},
                width: box.maxWidth,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _KeysPainter extends CustomPainter {
  _KeysPainter({
    required this.layout,
    required this.keysHeight,
    required this.labels,
    required this.held,
    required this.width,
  });

  final PianoLayout layout;
  final double keysHeight;
  final bool labels;
  final Set<int> held;
  final double width;

  static const _black = Color(0xFF2B2C32);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = EncoreColors.night);
    final w = layout.keyWidth;
    final from = layout.first.floor();
    final to = (layout.first + width / w).ceil().clamp(0, PianoKeys.whiteCount);
    const corner = Radius.circular(4);
    for (var i = from; i < to; i++) {
      final midi = PianoKeys.whiteMidi(i);
      final r = Rect.fromLTWH(layout.whiteLeft(i) + 1, 0, w - 2, keysHeight);
      canvas.drawRRect(
        RRect.fromRectAndCorners(r, bottomLeft: corner, bottomRight: corner),
        Paint()
          ..color = held.contains(midi)
              ? EncoreColors.amber
              : EncoreColors.paperWhite,
      );
      if (labels) _label(canvas, midi, r);
    }
    for (var i = from; i <= to; i++) {
      if (i <= 0 || i >= PianoKeys.whiteCount) continue;
      final midi = PianoKeys.whiteMidi(i) - 1;
      if (!PianoKeys.isBlack(midi)) continue;
      final r = layout.keyRect(midi);
      canvas.drawRRect(
        RRect.fromRectAndCorners(r, bottomLeft: corner, bottomRight: corner),
        Paint()..color = held.contains(midi) ? EncoreColors.amber : _black,
      );
    }
  }

  /// The note name under white key [r]; C keys stand out, to find the
  /// octave at a glance.
  void _label(Canvas canvas, int midi, Rect r) {
    final c = midi % 12 == 0;
    final text = TextPainter(
      text: TextSpan(
        text: PianoKeys.name(midi),
        style: EncoreText.sans(
          size: TextSize.caption,
          weight: c ? FontWeight.w700 : FontWeight.w500,
          color: c ? EncoreColors.textPrimary : EncoreColors.textMuted,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: r.width + 2);
    text.paint(
      canvas,
      Offset(
        r.center.dx - text.width / 2,
        keysHeight + (PianoKeyboard.labelStrip - text.height) / 2,
      ),
    );
    text.dispose();
  }

  @override
  bool shouldRepaint(_KeysPainter old) =>
      old.layout.first != layout.first ||
      old.layout.keyWidth != layout.keyWidth ||
      old.keysHeight != keysHeight ||
      old.labels != labels ||
      old.width != width ||
      !setEquals(old.held, held);
}
