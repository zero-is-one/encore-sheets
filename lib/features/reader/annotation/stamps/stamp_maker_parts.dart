import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/theme/ink_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'stamp_draw.dart';
import 'stamps.dart';

/// How high the stamp maker's paper is for a sheet [width] wide: the
/// same on every tab, so switching tabs moves nothing.
double makerPaperHeight(double width) => (width * 0.4).clamp(170.0, 240.0);

/// A small grey label over a group of choices.
class MakerLabel extends StatelessWidget {
  const MakerLabel(this.text, {this.trailing, super.key});

  final String text;

  /// Quieter words after the label.
  final String? trailing;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: text.toUpperCase(),
      children: [
        if (trailing case final t?)
          TextSpan(
            text: '  $t',
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textMuted,
            ),
          ),
      ],
    ),
    style: EncoreText.sans(
      size: TextSize.caption,
      weight: FontWeight.w600,
      color: EncoreColors.textTertiary,
    ).copyWith(letterSpacing: 0.5),
  );
}

/// The row of a tab's tools under the paper: the same place and look on
/// Draw, Text and Picture.
class MakerToolRow extends StatelessWidget {
  const MakerToolRow({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      runSpacing: 2,
      children: children,
    ),
  );
}

/// [child] faint and not tappable unless [enabled].
class MakerEnabled extends StatelessWidget {
  const MakerEnabled({required this.enabled, required this.child, super.key});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => enabled
      ? child
      : IgnorePointer(child: Opacity(opacity: 0.35, child: child));
}

/// A thin upright line between groups in a [MakerToolRow].
class MakerToolGap extends StatelessWidget {
  const MakerToolGap({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 22,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: EncoreColors.fillActive,
  );
}

/// One-of-several chips (fonts, picture colors), the chosen one amber.
/// [styleOf] sets a chip's lettering (each font in itself).
class MakerChoices<T> extends StatelessWidget {
  const MakerChoices({
    required this.options,
    required this.selected,
    required this.onSelect,
    this.styleOf,
    super.key,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T>? onSelect;
  final TextStyle Function(T value, Color color)? styleOf;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [
      for (final (value, label) in options)
        _chip(value, label, value == selected),
    ],
  );

  Widget _chip(T value, String label, bool on) {
    final color = on ? EncoreColors.ink : EncoreColors.textSecondary;
    final pick = onSelect;
    return Tap(
      onTap: pick == null ? null : () => pick(value),
      radius: 15,
      selected: on,
      color: on ? EncoreColors.amber : EncoreColors.fillRaised,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        child: Text(
          label,
          style:
              styleOf?.call(value, color) ??
              EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w600,
                color: color,
              ),
        ),
      ),
    );
  }
}

/// A paper-coloured box, as the stamp will look on the page.
class StampPaper extends StatelessWidget {
  const StampPaper({required this.child, this.height, super.key});

  final Widget child;
  final double? height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: EncoreColors.paperWhite,
      borderRadius: BorderRadius.circular(12),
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
