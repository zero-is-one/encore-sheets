import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';
import 'tone_panel.dart';

/// Tuner: Start tuner turns the microphone on, and it stays on with the
/// popover closed (the top bar showing the note) until Stop tuner. Shows
/// the heard note and how many cents sharp or flat on a −50…+50 scale,
/// against the reference pitch (A = 440 Hz) shared with [TonePanel].
class TunerPanel extends StatelessWidget {
  const TunerPanel({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = tools;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _listen(l10n),
        const SizedBox(height: 8),
        _Status(tools: t),
        const SizedBox(height: 12),
        AmberButton(
          icon: t.listening ? TablerIcons.player_stop : TablerIcons.microphone,
          label: t.listening ? l10n.tunerStop : l10n.tunerStart,
          height: 44,
          radius: 12,
          fontSize: 13.5,
          expand: true,
          onTap: t.toggleTuner,
        ),
        const SizedBox(height: 16),
        ReferencePitchRow(tools: t),
      ],
    );
  }

  Widget _listen(AppLocalizations l10n) {
    final cents = tools.heardCents;
    final inTune = cents.abs() <= 5;
    final number = NumberFormat.decimalPattern(l10n.localeName);
    final signed = '${cents >= 0 ? '+' : ''}${number.format(cents)}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tools.heardNote,
          style: EncoreText.serif(size: TextSize.hero, height: 1),
        ),
        const SizedBox(height: 4),
        Text(
          inTune
              ? l10n.tunerCentsInTune(signed)
              : cents > 0
              ? l10n.tunerCentsSharp(signed)
              : l10n.tunerCentsFlat(signed),
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: inTune ? EncoreColors.emerald : EncoreColors.amber,
          ),
        ),
        const SizedBox(height: 14),
        _Scale(cents: cents),
      ],
    );
  }
}

/// −50…+50 cent scale with a marker for [cents] and a green center zone.
class _Scale extends StatelessWidget {
  const _Scale({required this.cents});

  final int cents;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final x = w / 2 + (cents.clamp(-50, 50) / 50) * (w / 2);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 11,
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: EncoreColors.fillRaised,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Positioned(
                left: w / 2 - w * 0.05,
                width: w * 0.1,
                top: 11,
                child: Container(
                  height: 6,
                  color: EncoreColors.emerald.withValues(alpha: 0.5),
                ),
              ),
              Positioned(
                left: x - 1.5,
                top: 0,
                child: Container(
                  width: 3,
                  height: 28,
                  decoration: BoxDecoration(
                    color: EncoreColors.amber,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// What the microphone is doing: off, listening, the heard pitch in Hz, or
/// that it can't be used.
class _Status extends StatelessWidget {
  const _Status({required this.tools});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = tools;
    return Text(
      t.micDenied
          ? l10n.tunerMicDenied
          : t.listening
          ? t.heardHz == null
                ? l10n.tunerListening
                : l10n.tunerHz(
                    NumberFormat('0.0', l10n.localeName).format(t.heardHz!),
                  )
          : l10n.tunerMicOff,
      textAlign: TextAlign.center,
      style: EncoreText.sans(
        size: TextSize.caption,
        color: EncoreColors.textMuted,
      ),
    );
  }
}
