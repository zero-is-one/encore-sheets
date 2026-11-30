import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'metronome.dart';

/// Tempo dial: drag around the ring to change the tempo (one full turn is
/// 60 BPM), − and + on the ring step by 1, and the center is the tap-tempo
/// button. The knob on the ring follows the tempo and lights on the
/// downbeat while the metronome runs.
class TempoWheel extends StatefulWidget {
  const TempoWheel({required this.metronome, this.size = 220, super.key});

  final Metronome metronome;
  final double size;

  @override
  State<TempoWheel> createState() => _TempoWheelState();
}

class _TempoWheelState extends State<TempoWheel> {
  static const _bpmPerTurn = 60;

  /// Angle of the last drag position, and the fractional BPM carried over.
  double? _lastAngle;
  double _carry = 0;

  double _angleOf(Offset p) {
    final c = widget.size / 2;
    return math.atan2(p.dy - c, p.dx - c);
  }

  void _onPan(Offset p) {
    final a = _angleOf(p);
    final last = _lastAngle;
    _lastAngle = a;
    if (last == null) return;
    var d = a - last;
    if (d > math.pi) d -= 2 * math.pi;
    if (d < -math.pi) d += 2 * math.pi;
    _carry += d / (2 * math.pi) * _bpmPerTurn;
    final whole = _carry.truncate();
    if (whole != 0) {
      _carry -= whole;
      widget.metronome.setBpm(widget.metronome.bpm + whole);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.metronome;
    final s = widget.size;
    final ring = s * 0.2;
    // Knob angle: the tempo around one turn, starting at the top.
    final angle =
        (m.bpm % _bpmPerTurn) / _bpmPerTurn * 2 * math.pi - math.pi / 2;
    final r = s / 2 - ring / 2;
    final knob = Offset(
      s / 2 + r * math.cos(angle),
      s / 2 + r * math.sin(angle),
    );
    final downbeat = m.running && m.beat == 0;
    Widget onRing(double a, IconData icon, int delta) => Positioned(
      left: s / 2 + r * math.cos(a) - 18,
      top: s / 2 + r * math.sin(a) - 18,
      child: SizedBox.square(
        dimension: 36,
        child: Tap(
          onTap: () => m.setBpm(m.bpm + delta),
          radius: 18,
          child: Center(
            child: AppIcon(icon, size: 14, color: EncoreColors.white(0.75)),
          ),
        ),
      ),
    );
    return SizedBox.square(
      dimension: s,
      child: GestureDetector(
        onPanStart: (d) => _lastAngle = _angleOf(d.localPosition),
        onPanUpdate: (d) => _onPan(d.localPosition),
        onPanEnd: (_) => _lastAngle = null,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: EncoreColors.white(0.07),
                  border: Border.all(color: EncoreColors.white(0.08)),
                ),
              ),
            ),
            onRing(math.pi * 0.85, TablerIcons.minus, -1),
            onRing(math.pi * 1.15 + math.pi * 0.1, TablerIcons.plus, 1),
            Positioned(
              left: knob.dx - ring * 0.32,
              top: knob.dy - ring * 0.32,
              child: Container(
                width: ring * 0.64,
                height: ring * 0.64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: downbeat ? EncoreColors.amber : Colors.white,
                  boxShadow: const [
                    BoxShadow(color: Color(0x66000000), blurRadius: 8),
                  ],
                ),
              ),
            ),
            Center(
              child: SizedBox.square(
                dimension: s - ring * 2,
                child: Tap(
                  onTap: m.tap,
                  radius: s,
                  color: EncoreColors.ink,
                  border: Border.all(color: EncoreColors.white(0.1)),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Tap',
                          style: EncoreText.sans(
                            size: 15,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.tempoName,
                          style: EncoreText.sans(
                            size: 11,
                            color: EncoreColors.white(0.45),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
