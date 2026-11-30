import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'metronome.dart';
import 'tempo_wheel.dart';

/// Metronome: the tempo wheel with the time signature and tempo above it
/// and the autoturn beats per page and count-in measures below, the
/// Autoturn and Count in switches, and the Off / Audible / Visible / Both
/// mode bar that starts and stops it.
class MetronomePanel extends StatelessWidget {
  const MetronomePanel({required this.metronome, super.key});

  final Metronome metronome;

  /// Time signatures offered: beats per bar and the beat unit.
  static const _meters = [(2, 'four'), (3, 'four'), (4, 'four'), (6, 'eight')];

  @override
  Widget build(BuildContext context) {
    final m = metronome;
    final meter = _meters.indexWhere((e) => e.$1 == m.beatsPerBar);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 268,
          child: Stack(
            children: [
              Align(
                alignment: const Alignment(0, -0.1),
                child: TempoWheel(metronome: m),
              ),
              Positioned(
                left: 0,
                top: 0,
                child: _Corner(
                  value: '${m.beatsPerBar}',
                  unit: '/${_meters[meter < 0 ? 1 : meter].$2}',
                  // Tap cycles through the time signatures.
                  onTap: () => m.setBeatsPerBar(
                    _meters[(meter + 1) % _meters.length].$1,
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: _Corner(value: '${m.bpm}', unit: '/minute', end: true),
              ),
              Positioned(
                left: 0,
                bottom: 0,
                child: _Corner(
                  value: '${m.beatsPerPage}',
                  unit: 'beats / page',
                  // Steps a measure at a time.
                  onStep: (d) =>
                      m.setAutoturn(beats: m.beatsPerPage + d * m.beatsPerBar),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: _Corner(
                  value: '${m.countInMeasures}',
                  unit: 'measures',
                  end: true,
                  onStep: (d) => m.setCountIn(measures: m.countInMeasures + d),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _Switch(
              label: 'Autoturn',
              on: m.autoturn,
              onTap: () => m.setAutoturn(on: !m.autoturn),
            ),
            const Spacer(),
            _Switch(
              label: 'Count in',
              on: m.countIn,
              onTap: () => m.setCountIn(on: !m.countIn),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _ModeBar(mode: m.mode, onChanged: m.setMode),
      ],
    );
  }
}

/// A value in a corner of the wheel: big number, small unit, optional
/// − / + steppers ([onStep] with -1 or 1).
class _Corner extends StatelessWidget {
  const _Corner({
    required this.value,
    required this.unit,
    this.end = false,
    this.onTap,
    this.onStep,
  });

  final String value;
  final String unit;
  final bool end;
  final VoidCallback? onTap;
  final ValueChanged<int>? onStep;

  @override
  Widget build(BuildContext context) {
    final align = end ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    Widget step(IconData icon, int d) => SizedBox.square(
      dimension: 26,
      child: Tap(
        onTap: () => onStep!(d),
        radius: 13,
        color: EncoreColors.white(0.07),
        child: Center(
          child: AppIcon(icon, size: 10, color: EncoreColors.white(0.75)),
        ),
      ),
    );
    return Tap(
      onTap: onTap,
      radius: 8,
      child: Column(
        crossAxisAlignment: align,
        children: [
          Text(
            value,
            style: EncoreText.sans(
              size: 26,
              weight: FontWeight.w600,
              height: 1,
            ),
          ),
          Text(
            unit,
            style: EncoreText.sans(size: 10.5, color: EncoreColors.white(0.5)),
          ),
          if (onStep != null) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                step(TablerIcons.minus, -1),
                step(TablerIcons.plus, 1),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Pill switch (Autoturn, Count in); amber when on.
class _Switch extends StatelessWidget {
  const _Switch({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const amber = EncoreColors.amber;
    return Tap(
      onTap: onTap,
      radius: 16,
      color: on ? amber.withValues(alpha: 0.16) : EncoreColors.white(0.06),
      border: Border.all(
        color: on ? amber.withValues(alpha: 0.6) : EncoreColors.white(0.1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Text(
          label,
          style: EncoreText.sans(
            size: 12.5,
            weight: FontWeight.w500,
            color: on ? amber : EncoreColors.white(0.75),
          ),
        ),
      ),
    );
  }
}

/// Off / Audible / Visible / Both; choosing a mode starts the metronome,
/// Off stops it.
class _ModeBar extends StatelessWidget {
  const _ModeBar({required this.mode, required this.onChanged});

  final MetronomeMode mode;
  final ValueChanged<MetronomeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        spacing: 3,
        children: [
          for (final m in MetronomeMode.values)
            Expanded(
              child: SizedBox(
                height: 36,
                child: Tap(
                  onTap: () => onChanged(m),
                  radius: 9,
                  color: m == mode
                      ? (m == MetronomeMode.off
                            ? Colors.white
                            : EncoreColors.amber)
                      : Colors.transparent,
                  child: Center(
                    child: Text(
                      m.label,
                      style: EncoreText.sans(
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: m == mode
                            ? EncoreColors.ink
                            : EncoreColors.white(0.75),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
