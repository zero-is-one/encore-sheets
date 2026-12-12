import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/theme/ink_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'stamp_draw.dart';
import 'stamps.dart';

/// A small grey label over a group of choices.
class MakerLabel extends StatelessWidget {
  const MakerLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 5),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textTertiary,
      ),
    ),
  );
}

/// One-of-several chips (fonts, frames), the chosen one amber.
class MakerChoices<T> extends StatelessWidget {
  const MakerChoices({
    required this.options,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [
      for (final (value, label) in options)
        Tap(
          onTap: () => onSelect(value),
          radius: 15,
          color: value == selected
              ? EncoreColors.amber
              : EncoreColors.fillRaised,
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Text(
              label,
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w600,
                color: value == selected
                    ? EncoreColors.ink
                    : EncoreColors.textSecondary,
              ),
            ),
          ),
        ),
    ],
  );
}

/// A paper-coloured box, as the stamp will look on the page.
class StampPaper extends StatelessWidget {
  const StampPaper({required this.child, this.height = 96, super.key});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: EncoreColors.paperWhite,
      borderRadius: BorderRadius.circular(10),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// Placed stamp [id] at font size [size], shrunk if needed to fit, centred.
class StampIdPreview extends StatelessWidget {
  const StampIdPreview({required this.id, required this.size, super.key});

  final String id;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _IdPainter(id, size));
}

class _IdPainter extends CustomPainter {
  _IdPainter(this.id, this.size) : super(repaint: StampImages.shared);

  final String id;
  final double size;

  @override
  void paint(Canvas canvas, Size box) {
    final e = stampExtent(id, size) ?? Size.square(size);
    final fit = [
      1.0,
      if (e.width > 0) (box.width - 16) / e.width,
      if (e.height > 0) (box.height - 12) / e.height,
    ].reduce((a, b) => a < b ? a : b);
    paintStamp(
      canvas,
      box.center(Offset.zero),
      id,
      size * fit,
      InkColors.black,
    );
  }

  @override
  bool shouldRepaint(_IdPainter old) => old.id != id || old.size != size;
}
