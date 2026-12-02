import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'practice_tools.dart';
import 'tone_panel.dart';

/// Tuner: listens through the microphone while shown, and shows the heard
/// note and how many cents sharp or flat on a −50…+50 scale, against the
/// reference pitch (A = 440 Hz by default) shared with [TonePanel].
class TunerPanel extends StatelessWidget {
  const TunerPanel({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final t = tools;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Microphone(tools: t, child: _listen(context.l10n)),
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
        Text(tools.heardNote, style: EncoreText.serif(size: 56, height: 1)),
        const SizedBox(height: 4),
        Text(
          inTune
              ? l10n.tunerCentsInTune(signed)
              : cents > 0
              ? l10n.tunerCentsSharp(signed)
              : l10n.tunerCentsFlat(signed),
          style: EncoreText.sans(
            size: 12,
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
                    color: EncoreColors.white(0.08),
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

/// Keeps the tuner's microphone on while it's shown, and says when it
/// can't be used.
class _Microphone extends StatefulWidget {
  const _Microphone({required this.tools, required this.child});

  final PracticeTools tools;
  final Widget child;

  @override
  State<_Microphone> createState() => _MicrophoneState();
}

class _MicrophoneState extends State<_Microphone> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.tools.listen(true));
  }

  @override
  void dispose() {
    unawaited(widget.tools.listen(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = widget.tools;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        widget.child,
        const SizedBox(height: 8),
        Text(
          t.micDenied
              ? l10n.tunerMicDenied
              : t.listening
              ? t.heardHz == null
                    ? l10n.tunerListening
                    : l10n.tunerHz(
                        NumberFormat('0.0', l10n.localeName).format(t.heardHz!),
                      )
              : l10n.tunerMicOff,
          style: EncoreText.sans(size: 11, color: EncoreColors.white(0.45)),
        ),
      ],
    );
  }
}
