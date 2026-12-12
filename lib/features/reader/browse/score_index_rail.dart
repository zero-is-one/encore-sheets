import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// Letter index along the score list's right edge: [letters], from `#`
/// and A–Z to the alphabets of other scripts in the list. Tap a letter or drag along
/// the rail to jump: [onLetter] fires each time the letter under the
/// finger changes, and a bubble beside the finger shows it. Letters in
/// [available] are lit; the rest are dimmed but still jump (to the next
/// letter that has scores). When the rail is too short for every letter,
/// it shows some with dots between, and dragging still reaches them all.
class ScoreIndexRail extends StatefulWidget {
  const ScoreIndexRail({
    required this.letters,
    required this.available,
    required this.onLetter,
    this.reversed = false,
    super.key,
  });

  /// Z to A (then #), for a list in descending order.
  final bool reversed;

  static const width = 24.0;

  /// Shortest height per shown letter before letters fold into dots.
  static const letterHeight = 15.0;

  /// Top to bottom with the list ascending ([railLetters]).
  final List<String> letters;

  final Set<String> available;
  final ValueChanged<String> onLetter;

  @override
  State<ScoreIndexRail> createState() => _ScoreIndexRailState();
}

class _ScoreIndexRailState extends State<ScoreIndexRail> {
  String? _active;
  double _y = 0;

  /// The rail's letters, top to bottom.
  List<String> get _all =>
      widget.reversed ? widget.letters.reversed.toList() : widget.letters;

  void _pick(double dy, double height) {
    final all = _all;
    final i = (dy / height * all.length).floor().clamp(0, all.length - 1);
    final letter = all[i];
    setState(() => _y = dy.clamp(0, height));
    if (letter == _active) return;
    setState(() => _active = letter);
    HapticFeedback.selectionClick();
    widget.onLetter(letter);
  }

  void _release() => setState(() => _active = null);

  /// The letters to draw for [height], with null for a dot.
  List<String?> _shown(double height) {
    final all = _all;
    if (height / all.length >= ScoreIndexRail.letterHeight) return all;
    var slots = (height / ScoreIndexRail.letterHeight).floor().clamp(3, 99);
    if (slots.isEven) slots--;
    final letters = (slots + 1) ~/ 2;
    return [
      for (var k = 0; k < letters; k++) ...[
        if (k > 0) null,
        all[(k * (all.length - 1) / (letters - 1)).round()],
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final height = c.maxHeight;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _pick(d.localPosition.dy, height),
              onTapUp: (_) => _release(),
              onVerticalDragStart: (d) => _pick(d.localPosition.dy, height),
              onVerticalDragUpdate: (d) => _pick(d.localPosition.dy, height),
              onVerticalDragEnd: (_) => _release(),
              onVerticalDragCancel: _release,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                decoration: BoxDecoration(
                  color: _active == null
                      ? Colors.transparent
                      : EncoreColors.fillRaised,
                  borderRadius: BorderRadius.circular(ScoreIndexRail.width),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [for (final l in _shown(height)) _letter(l)],
                ),
              ),
            ),
          ),
          if (_active case final active?)
            Positioned(
              right: ScoreIndexRail.width + 12,
              top: (_y - 28).clamp(0, (height - 56).clamp(0, height)),
              child: IgnorePointer(child: _bubble(active)),
            ),
        ],
      );
    },
  );

  Widget _letter(String? letter) => SizedBox(
    width: ScoreIndexRail.width,
    child: Text(
      letter ?? '•',
      textAlign: TextAlign.center,
      style: EncoreText.sans(
        size: TextSize.caption,
        weight: FontWeight.w600,
        // Tight lines: the rail fits a letter every letterHeight px.
        height: 1,
        color: switch (letter) {
          null => EncoreColors.iconFaint,
          final l when l == _active => Colors.white,
          final l when widget.available.contains(l) => EncoreColors.amber,
          _ => EncoreColors.fillStrong,
        },
      ),
    ),
  );

  Widget _bubble(String letter) => Container(
    width: 56,
    height: 56,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: EncoreColors.border),
      boxShadow: const [
        BoxShadow(
          color: EncoreColors.scrimLight,
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Text(
      letter,
      style: EncoreText.serif(
        size: TextSize.display,
        color: EncoreColors.amber,
      ),
    ),
  );
}
