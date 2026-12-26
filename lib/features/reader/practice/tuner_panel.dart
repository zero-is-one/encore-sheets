import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'instrument_key.dart';
import 'practice_tools.dart';
import 'tone_panel.dart';

/// Tuner: Start tuner turns the microphone on, and it stays on with the
/// popover closed (the top bar showing the note) until Stop tuner. Shows
/// the heard note and how many cents sharp or flat on a −50…+50 scale,
/// against the score's tuning (Tuning A4 =) and for the player's
/// instrument (Instrument in), both shared with [TonePanel]. Gray, with no
/// reading, until a note is heard.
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
        const SizedBox(height: 8),
        const InstrumentKeyRow(),
      ],
    );
  }

  Widget _listen(AppLocalizations l10n) {
    final t = tools;
    final r = TunerReading.of(t, l10n);
    final idle = r.idle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          r.note,
          style: EncoreText.serif(
            size: TextSize.hero,
            height: 1,
            color: idle ? EncoreColors.textMuted : null,
          ),
        ),
        const SizedBox(height: 4),
        // Why the name differs from the note that sounds. It keeps its
        // line while idle, so the panel doesn't jump at the first note.
        if (!instrumentKey.isConcert)
          Text(
            idle ? '' : l10n.tunerSounds(t.heardSounding ?? '–'),
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
        Text(
          r.says,
          style: EncoreText.sans(size: TextSize.footnote, color: r.color),
        ),
        const SizedBox(height: 14),
        TunerScale(cents: r.cents, idle: idle),
      ],
    );
  }
}

/// What the tuner says now: the [note] heard and how far off it is.
class TunerReading {
  TunerReading._(this.note, this.says, this.color, this.cents, this.idle);

  factory TunerReading.of(PracticeTools t, AppLocalizations l10n) {
    // Nothing heard (the microphone off, or nothing played yet): gray, with
    // what it's doing in place of the cents. No reading means not in tune.
    if (!t.listening || t.heardHz == null) {
      return TunerReading._(
        '–',
        t.listening ? l10n.tunerListening : l10n.tunerMicOff,
        EncoreColors.textMuted,
        0,
        true,
      );
    }
    final cents = t.heardCents;
    final inTune = cents.abs() <= 5;
    final number = NumberFormat.decimalPattern(l10n.localeName);
    final signed = '${cents >= 0 ? '+' : ''}${number.format(cents)}';
    return TunerReading._(
      t.heardNote,
      inTune
          ? l10n.tunerCentsInTune(signed)
          : cents > 0
          ? l10n.tunerCentsSharp(signed)
          : l10n.tunerCentsFlat(signed),
      inTune ? EncoreColors.emerald : EncoreColors.textPrimary,
      cents,
      false,
    );
  }

  final String note;

  /// "+2 cents · in tune", or that it's listening or off.
  final String says;
  final Color color;
  final int cents;

  /// No note is heard.
  final bool idle;
}

/// −50…+50 cent scale with a marker for [cents] and a green center zone;
/// all gray while [idle].
class TunerScale extends StatelessWidget {
  const TunerScale({required this.cents, required this.idle, super.key});

  final int cents;
  final bool idle;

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
                  color: idle
                      ? EncoreColors.fillStrong
                      : EncoreColors.emerald.withValues(alpha: 0.5),
                ),
              ),
              Positioned(
                left: x - 1.5,
                top: 0,
                child: Container(
                  width: 3,
                  height: 28,
                  decoration: BoxDecoration(
                    color: idle
                        ? EncoreColors.iconFaint
                        : cents.abs() <= 5
                        ? EncoreColors.emerald
                        : EncoreColors.textPrimary,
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

/// The heard pitch in Hz, or that the microphone can't be used (blank
/// otherwise: the line above says whether it's listening).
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
          : t.listening && t.heardHz != null
          ? l10n.tunerHz(
              NumberFormat('0.0', l10n.localeName).format(t.heardHz!),
            )
          : '',
      textAlign: TextAlign.center,
      style: EncoreText.sans(
        size: TextSize.caption,
        color: EncoreColors.textMuted,
      ),
    );
  }
}
