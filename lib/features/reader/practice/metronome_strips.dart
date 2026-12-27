import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'beat_notes.dart';
import 'metronome.dart';

/// The time signatures, stacked as in print, on one line: those that count
/// quarters, then those that count eighths.
class MeterStrip extends StatelessWidget {
  const MeterStrip({required this.metronome, super.key});

  final Metronome metronome;

  /// The meters offered, by the number on top (what's saved).
  static const _quarters = [2, 3, 4, 5];
  static const _eighths = [6, 7, 9, 12];

  @override
  Widget build(BuildContext context) {
    Widget cell(int beats, int unit) => Expanded(
      child: _Cell(
        label: '$beats/$unit',
        on: beats == metronome.meter,
        onTap: () => metronome.setMeter(beats),
        builder: (color) => CustomPaint(
          size: const Size(24, 28),
          painter: _SignaturePainter(beats, unit, color),
        ),
      ),
    );
    return ChoiceStrip(
      children: [
        for (final beats in _quarters) cell(beats, 4),
        Container(
          width: 1,
          height: 24,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          color: EncoreColors.fillStrong,
        ),
        for (final beats in _eighths) cell(beats, 8),
      ],
    );
  }
}

/// One beat is an eighth or a dotted quarter, where the time signature has
/// the choice.
class BeatUnitStrip extends StatelessWidget {
  const BeatUnitStrip({required this.metronome, super.key});

  final Metronome metronome;

  @override
  Widget build(BuildContext context) => ChoiceStrip(
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            context.l10n.metronomeOneBeatIs,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w500,
              color: EncoreColors.textPrimary,
            ),
          ),
        ),
      ),
      BeatChoice(
        dotted: metronome.dottedBeat,
        onChanged: metronome.setDottedBeat,
        width: 72,
      ),
    ],
  );
}

/// The two notes a beat can be in 6/8, 9/8 and 12/8, for a [ChoiceStrip].
class BeatChoice extends StatelessWidget {
  const BeatChoice({
    required this.dotted,
    required this.onChanged,
    required this.width,
    this.height = 42,
    super.key,
  });

  final bool dotted;
  final ValueChanged<bool> onChanged;

  /// Of each note's cell.
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final unit in const [BeatUnit.eighth, BeatUnit.dottedQuarter])
        SizedBox(
          width: width,
          child: _Cell(
            label: unit.label(context.l10n),
            tooltip: true,
            height: height,
            on: dotted == (unit == BeatUnit.dottedQuarter),
            onTap: () => onChanged(unit == BeatUnit.dottedQuarter),
            builder: (color) => BeatNotes(count: 1, unit: unit, color: color),
          ),
        ),
    ],
  );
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
    final names = switch (m.unit) {
      BeatUnit.quarter => [
        l10n.metronomeBeatsOnly,
        l10n.metronomeEighths,
        l10n.metronomeTriplets,
        l10n.metronomeSixteenths,
      ],
      BeatUnit.eighth => [
        l10n.metronomeBeatsOnly,
        l10n.metronomeSixteenths,
        l10n.metronomeTriplets,
        l10n.metronomeThirtySeconds,
      ],
      BeatUnit.dottedQuarter => [
        l10n.metronomeBeatsOnly,
        l10n.metronomeEighths,
        l10n.metronomeSixteenths,
      ],
    };
    return ChoiceStrip(
      children: [
        for (final (i, clicks) in m.unit.clicks.indexed)
          Expanded(
            child: _Cell(
              label: names[i],
              tooltip: true,
              on: clicks == m.subdivision,
              onTap: () => m.setSubdivision(clicks),
              builder: (color) =>
                  BeatNotes(count: clicks, unit: m.unit, color: color),
            ),
          ),
      ],
    );
  }
}

/// Choices side by side in one box, across the width unless it [shrink]s.
class ChoiceStrip extends StatelessWidget {
  const ChoiceStrip({required this.children, this.shrink = false, super.key});

  final List<Widget> children;
  final bool shrink;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      mainAxisSize: shrink ? MainAxisSize.min : MainAxisSize.max,
      children: children,
    ),
  );
}

/// One choice of a [ChoiceStrip]: white when it's the one in use.
class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.on,
    required this.onTap,
    required this.builder,
    this.tooltip = false,
    this.height = 42,
  });

  /// What screen readers call it, and its [tooltip].
  final String label;
  final bool tooltip;
  final double height;
  final bool on;
  final VoidCallback onTap;

  /// Its picture, in the given color.
  final Widget Function(Color color) builder;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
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
