import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import 'beat_dot.dart';
import 'metronome.dart';

const _small = 5.0;

Widget _dot(double size, Color color) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(shape: BoxShape.circle, color: color),
);

/// The metronome's lights: one for each beat of the bar, with a small one
/// for each click between them. The one sounding is amber on the beat,
/// white between, and sky blue while counting in. Build it again as the
/// metronome changes.
class BeatLights extends StatelessWidget {
  const BeatLights({required this.metronome, super.key});

  final Metronome metronome;

  @override
  Widget build(BuildContext context) {
    final m = metronome;
    final split = m.subdivision > 1;
    Color color(int beat, int part) {
      if (!m.running || beat != m.beat || part != m.part.value) {
        return EncoreColors.fillStrong;
      }
      if (m.countingIn) return EncoreColors.sky;
      return part == 0 ? EncoreColors.amber : Colors.white;
    }

    return ValueListenableBuilder(
      valueListenable: m.part,
      builder: (context, _, _) => Wrap(
        alignment: WrapAlignment.center,
        spacing: split ? 7 : 10,
        runSpacing: 8,
        children: [
          for (var b = 0; b < m.beatsPerBar; b++)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                for (var p = 0; p < m.subdivision; p++)
                  _dot(p == 0 ? 12 : _small, color(b, p)),
              ],
            ),
        ],
      ),
    );
  }
}

/// The beat playing, small: a dot that blinks on it, then one for each
/// click before the next.
class BeatParts extends StatelessWidget {
  const BeatParts({required this.metronome, super.key});

  final Metronome metronome;

  @override
  Widget build(BuildContext context) {
    final m = metronome;
    final beat = BeatDot(metronome: m, size: 8);
    if (m.subdivision == 1) return beat;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        // As wide on the downbeat, when it's bigger.
        SizedBox(width: 9, child: Center(child: beat)),
        ValueListenableBuilder(
          valueListenable: m.part,
          builder: (context, part, _) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              for (var p = 1; p < m.subdivision; p++)
                _dot(
                  _small,
                  p == part ? Colors.white : EncoreColors.fillStrong,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
