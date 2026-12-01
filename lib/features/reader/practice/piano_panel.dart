import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';

/// Two-octave keyboard from C4; tapping a key marks it as the last note
/// played (no sound yet).
class PianoPanel extends StatelessWidget {
  const PianoPanel({required this.tools, super.key});

  final PracticeTools tools;

  static const _whites = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];

  /// White-key index each sharp sits after (C#, D#, F#, G#, A#).
  static const _sharpsAfter = [0, 1, 3, 4, 5];

  @override
  Widget build(BuildContext context) {
    final last = tools.lastNote;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          last ?? context.l10n.practicePianoTapKey,
          style: EncoreText.sans(
            size: last == null ? 12 : 18,
            weight: last == null ? FontWeight.w400 : FontWeight.w600,
            color: last == null ? EncoreColors.white(0.5) : EncoreColors.amber,
          ),
        ),
        const SizedBox(height: 10),
        // A keyboard runs low to high from the left in every language.
        SizedBox(
          height: 120,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: _keyboard(),
          ),
        ),
      ],
    );
  }

  Widget _keyboard() {
    final last = tools.lastNote;
    return LayoutBuilder(
      builder: (context, box) {
        const count = 14;
        final keyW = box.maxWidth / count;
        final notes = [
          for (var i = 0; i < count; i++) '${_whites[i % 7]}${4 + i ~/ 7}',
        ];
        return Stack(
          children: [
            Row(
              children: [
                for (final n in notes)
                  _key(n, keyW, 120, white: true, on: n == last),
              ],
            ),
            for (var octave = 0; octave < 2; octave++)
              for (final after in _sharpsAfter)
                Positioned(
                  left: (octave * 7 + after + 1) * keyW - keyW * 0.3,
                  top: 0,
                  child: _key(
                    '${_whites[after]}♯${4 + octave}',
                    keyW * 0.6,
                    74,
                    white: false,
                    on: '${_whites[after]}♯${4 + octave}' == last,
                  ),
                ),
          ],
        );
      },
    );
  }

  Widget _key(
    String note,
    double width,
    double height, {
    required bool white,
    required bool on,
  }) => Tap(
    onTap: () => tools.playNote(note),
    radius: 4,
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: on
            ? EncoreColors.amber
            : white
            ? EncoreColors.paperWhite
            : EncoreColors.ink,
        border: Border.all(color: const Color(0x33000000)),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(4)),
      ),
    ),
  );
}
