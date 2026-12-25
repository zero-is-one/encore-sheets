import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'beat_notes.dart';
import 'metronome.dart';

/// The time signatures, stacked as in print, on one line: those that count
/// quarters, then those that count eighths.
class MeterStrip extends StatelessWidget {
  const MeterStrip({required this.metronome, super.key});

  final Metronome metronome;

  /// The meters offered, by beats in a bar (what's saved).
  static const _quarters = [2, 3, 4, 5];
  static const _eighths = [6, 7, 9, 12];

  @override
  Widget build(BuildContext context) {
    Widget cell(int beats, int unit) => _Cell(
      label: '$beats/$unit',
      on: beats == metronome.beatsPerBar,
      onTap: () => metronome.setBeatsPerBar(beats),
      builder: (color) => CustomPaint(
        size: const Size(24, 28),
        painter: _SignaturePainter(beats, unit, color),
      ),
    );
    return _Strip([
      for (final beats in _quarters) cell(beats, 4),
      Container(
        width: 1,
        height: 24,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        color: EncoreColors.fillStrong,
      ),
      for (final beats in _eighths) cell(beats, 8),
    ]);
  }
}

/// What clicks between the beats, each choice drawn as the notes of one
/// beat.
class SubdivisionStrip extends StatelessWidget {
  const SubdivisionStrip({required this.metronome, super.key});

  final Metronome metronome;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = metronome;
    final eighths = m.beatIsEighth;
    final names = [
      l10n.metronomeBeatsOnly,
      if (eighths) l10n.metronomeSixteenths else l10n.metronomeEighths,
      l10n.metronomeTriplets,
      if (eighths) l10n.metronomeThirtySeconds else l10n.metronomeSixteenths,
    ];
    return _Strip([
      for (final (i, name) in names.indexed)
        _Cell(
          label: name,
          tooltip: true,
          on: i + 1 == m.subdivision,
          onTap: () => m.setSubdivision(i + 1),
          builder: (color) =>
              BeatNotes(count: i + 1, eighths: eighths, color: color),
        ),
    ]);
  }
}

/// Choices side by side in one box.
class _Strip extends StatelessWidget {
  const _Strip(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(children: children),
  );
}

/// One choice of a [_Strip]: white when it's the one in use.
class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.on,
    required this.onTap,
    required this.builder,
    this.tooltip = false,
  });

  /// What screen readers call it, and its [tooltip].
  final String label;
  final bool tooltip;
  final bool on;
  final VoidCallback onTap;

  /// Its picture, in the given color.
  final Widget Function(Color color) builder;

  @override
  Widget build(BuildContext context) => Expanded(
    child: SizedBox(
      height: 42,
      child: Tap(
        onTap: onTap,
        radius: 11,
        color: on ? Colors.white : Colors.transparent,
        selected: on,
        tooltip: tooltip ? label : null,
        semanticLabel: tooltip ? null : label,
        child: Center(
          child: builder(on ? EncoreColors.ink : EncoreColors.textSecondary),
        ),
      ),
    ),
  );
}

/// A time signature in the music font's own digits, whose em is the four
/// spaces of a staff: each number is two of them high, with a little air
/// between the two.
class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.beats, this.unit, this.color);

  final int beats;
  final int unit;
  final Color color;

  static const _air = 0.25;

  @override
  void paint(Canvas canvas, Size size) {
    final space = size.height / (4 + _air);
    void number(int value, double middle) {
      final digits = TextPainter(
        text: TextSpan(
          // SMuFL's time signature digits, centered on their baseline.
          text: String.fromCharCodes([
            for (final c in '$value'.codeUnits) 0xE080 + c - 0x30,
          ]),
          style: TextStyle(
            fontFamily: 'Bravura',
            fontSize: space * 4,
            color: color,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final baseline = digits.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      digits
        ..paint(
          canvas,
          Offset((size.width - digits.width) / 2, middle * space - baseline),
        )
        ..dispose();
    }

    number(beats, 1);
    number(unit, 3 + _air);
  }

  @override
  bool shouldRepaint(_SignaturePainter old) =>
      old.beats != beats || old.unit != unit || old.color != color;
}
