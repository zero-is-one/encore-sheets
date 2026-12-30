import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'audio/pitch.dart';
import 'instrument_key.dart';
import 'practice_tool_strip.dart';
import 'practice_tools.dart';

/// The Tone tool: pick a note and octave and play it as a steady reference
/// tone to tune against, alone or with its fifth, from the reference pitch and instrument key
/// shared with the tuner.
/// It keeps playing while another tool is shown.
class TonePanel extends StatelessWidget {
  const TonePanel({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = tools;
    final number = NumberFormat('0.0', l10n.localeName);
    final hz = l10n.tunerHz(
      [t.toneHz, if (t.toneFifth) t.toneFifthHz].map(number.format).join(' + '),
    );
    final panel = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Two notes can be wider than a narrow window leaves room for.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: 28,
            children: [
              for (final name in t.toneNames)
                Text(
                  name,
                  style: EncoreText.serif(
                    size: TextSize.hero,
                    height: 1,
                    color: t.tonePlaying ? EncoreColors.amber : Colors.white,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          switch (t.toneSounding) {
            final note? => '${l10n.tunerSounds(note)} · $hz',
            null => hz,
          },
          textAlign: TextAlign.center,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
        const SizedBox(height: 12),
        for (final row in [0, 6])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              spacing: 4,
              children: [for (var i = row; i < row + 6; i++) _noteChip(i)],
            ),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.tunerOctave(t.toneOctave),
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ),
            for (final (icon, delta) in [
              (TablerIcons.minus, -1),
              (TablerIcons.plus, 1),
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: RoundIconButton(
                  icon: icon,
                  size: 32,
                  background: EncoreColors.fillRaised,
                  tooltip: delta < 0
                      ? l10n.tunerOctaveDown
                      : l10n.tunerOctaveUp,
                  onTap: () => t.setToneOctave(t.toneOctave + delta),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        AmberButton(
          icon: t.tonePlaying
              ? TablerIcons.player_stop
              : TablerIcons.player_play,
          label: t.tonePlaying ? l10n.tunerStopTone : l10n.tunerPlayTone,
          height: 44,
          radius: 12,
          fontSize: 13.5,
          expand: true,
          onTap: t.toggleTone,
        ),
        const SizedBox(height: 16),
        ReferencePitchRow(tools: t),
        const SizedBox(height: 8),
        const InstrumentKeyRow(),
        const SizedBox(height: 8),
        _FifthRow(tools: t),
      ],
    );
    // In a short window it scrolls, in what the popover's heading and the
    // bar over it leave.
    final room =
        MediaQuery.sizeOf(context).height -
        MediaQuery.paddingOf(context).vertical -
        150 -
        PracticeToolStrip.extraIn(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: math.max(160, room)),
      child: SingleChildScrollView(primary: false, child: panel),
    );
  }

  Widget _noteChip(int i) {
    final on = i == tools.toneNote;
    return Expanded(
      child: SizedBox(
        height: 32,
        child: Tap(
          onTap: () => tools.setToneNote(i),
          radius: 8,
          color: on ? Colors.white : EncoreColors.fill,
          child: Center(
            child: Text(
              noteNames[i],
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w500,
                color: on ? EncoreColors.ink : EncoreColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Play the fifth too" with a switch; the whole row toggles.
class _FifthRow extends StatelessWidget {
  const _FifthRow({required this.tools});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      toggled: tools.toneFifth,
      child: Tap(
        onTap: tools.toggleToneFifth,
        radius: 8,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            spacing: 6,
            children: [
              Expanded(
                child: Text(
                  context.l10n.tunerFifth,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textSecondary,
                  ),
                ),
              ),
              EncoreSwitch(
                value: tools.toneFifth,
                onTap: tools.toggleToneFifth,
                standalone: false,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// "Tuning A4 = 440 Hz" (the score's) with − / +, under both the tuner and
/// the tone.
class ReferencePitchRow extends StatelessWidget {
  const ReferencePitchRow({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) => _StepRow(
    label: context.l10n.tuningA4(tools.referencePitch),
    down: context.l10n.tunerPitchDown,
    up: context.l10n.tunerPitchUp,
    onStep: (by) => tools.setReferencePitch(tools.referencePitch + by),
  );
}

/// "Instrument in B♭" (the player's, in every score) with − / +, under
/// [ReferencePitchRow].
class InstrumentKeyRow extends StatelessWidget {
  const InstrumentKeyRow({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: instrumentKey,
    builder: (context, _) => _StepRow(
      label: context.l10n.tunerInstrument(instrumentKey.name),
      down: context.l10n.tunerInstrumentDown,
      up: context.l10n.tunerInstrumentUp,
      onStep: instrumentKey.step,
    ),
  );
}

/// A setting's [label] with − / + beside it, named [down] and [up].
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.label,
    required this.down,
    required this.up,
    required this.onStep,
  });

  final String label;
  final String down;
  final String up;

  /// Called with -1 or 1.
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textSecondary,
          ),
        ),
      ),
      for (final (icon, by) in [(TablerIcons.minus, -1), (TablerIcons.plus, 1)])
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6),
          child: RoundIconButton(
            icon: icon,
            size: 32,
            background: EncoreColors.fillRaised,
            tooltip: by < 0 ? down : up,
            onTap: () => onStep(by),
          ),
        ),
    ],
  );
}
