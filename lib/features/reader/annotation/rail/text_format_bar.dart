import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../ink/ink_style.dart';
import '../ink/ink_text_metrics.dart';
import 'text_look.dart';

/// The format bar's popovers.
enum TextFormatPop { font, size, align, color, fill, border, more, looks }

/// The Text tool's format bar: the font, the size with - and +, bold,
/// italic, then buttons for alignment, text color, fill, border, spacing
/// and box, and saved looks, each opening its popover ([open] is lit), and
/// Done when [onDone] is given. Groups wrap onto more rows when narrow.
class TextFormatBar extends StatelessWidget {
  const TextFormatBar({
    required this.look,
    required this.onChange,
    required this.open,
    required this.onOpen,
    required this.keys,
    this.onDone,
    super.key,
  });

  final TextLook look;
  final ValueChanged<TextLook> onChange;
  final TextFormatPop? open;
  final ValueChanged<TextFormatPop> onOpen;

  /// Each popover's button, to open the popover under it.
  final Map<TextFormatPop, GlobalKey> keys;
  final VoidCallback? onDone;

  /// The next size up (or down) from [size].
  static double stepSize(double size, {required bool up}) {
    const steps = TextLook.sizeSteps;
    return up
        ? steps.firstWhere((s) => s > size + 0.01, orElse: () => steps.last)
        : steps.lastWhere((s) => s < size - 0.01, orElse: () => steps.first);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final l = look;
    Widget pop(TextFormatPop p, String tip, Widget child) => _BarButton(
      key: keys[p],
      tooltip: tip,
      open: open == p,
      onTap: () => onOpen(p),
      child: child,
    );
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _Group([
          _FontButton(
            key: keys[TextFormatPop.font],
            font: l.font,
            open: open == TextFormatPop.font,
            onTap: () => onOpen(TextFormatPop.font),
          ),
          const SizedBox(width: 4),
          _SizeStepper(
            size: l.size,
            sizeKey: keys[TextFormatPop.size],
            open: open == TextFormatPop.size,
            onOpen: () => onOpen(TextFormatPop.size),
            onStep: (up) =>
                onChange(l.copyWith(size: stepSize(l.size, up: up))),
          ),
        ]),
        _Group([
          _BarButton(
            tooltip: l10n.annotationTextBold,
            on: l.bold,
            onTap: () => onChange(l.copyWith(bold: !l.bold)),
            child: const AppIcon(TablerIcons.bold, size: 16),
          ),
          _BarButton(
            tooltip: l10n.annotationTextItalic,
            on: l.italic,
            onTap: () => onChange(l.copyWith(italic: !l.italic)),
            child: const AppIcon(TablerIcons.italic, size: 16),
          ),
          pop(
            TextFormatPop.align,
            l10n.annotationTextAlign,
            AppIcon(switch (l.align) {
              InkAlign.left => TablerIcons.align_left,
              InkAlign.center => TablerIcons.align_center,
              InkAlign.right => TablerIcons.align_right,
            }, size: 16),
          ),
        ]),
        _Group([
          pop(
            TextFormatPop.color,
            l10n.annotationTextColor,
            _Swatched(TablerIcons.letter_a, l.color),
          ),
          pop(
            TextFormatPop.fill,
            l10n.annotationTextFill,
            _Swatched(TablerIcons.bucket_droplet, l.fill),
          ),
          pop(
            TextFormatPop.border,
            l10n.annotationTextBorder,
            _Swatched(TablerIcons.square, l.border ? l.borderColor : null),
          ),
          pop(
            TextFormatPop.more,
            l10n.annotationTextMore,
            const AppIcon(TablerIcons.line_height, size: 16),
          ),
        ]),
        _Group([
          pop(
            TextFormatPop.looks,
            l10n.annotationTextFavourites,
            const AppIcon(TablerIcons.star, size: 16),
          ),
          if (onDone case final done?) ...[
            const SizedBox(width: 4),
            SizedBox(
              height: 36,
              child: Tap(
                onTap: done,
                radius: 9,
                color: EncoreColors.amber,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      l10n.commonDone,
                      style: EncoreText.sans(
                        size: TextSize.callout,
                        weight: FontWeight.w600,
                        color: EncoreColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ],
    );
  }
}

/// Buttons kept together on one row of the bar.
class _Group extends StatelessWidget {
  const _Group(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, spacing: 2, children: children);
}

/// A square button of the bar: amber while [on] (bold, italic), lit while
/// its popover is [open].
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
    this.on = false,
    this.open,
    super.key,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final bool on;

  /// Whether its popover shows; null for a button without one.
  final bool? open;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: open == null ? on : null,
    expanded: open,
    child: Tooltip(
      message: tooltip,
      child: SizedBox.square(
        dimension: 36,
        child: Tap(
          onTap: onTap,
          radius: 9,
          color: on
              ? EncoreColors.amber.withValues(alpha: 0.2)
              : open ?? false
              ? EncoreColors.fillActive
              : Colors.transparent,
          child: IconTheme.merge(
            data: IconThemeData(color: on ? EncoreColors.amber : Colors.white),
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

/// [icon] over a bar of [color]; a faint bar when there's none.
class _Swatched extends StatelessWidget {
  const _Swatched(this.icon, this.color);

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppIcon(icon, size: 14, color: Colors.white),
      const SizedBox(height: 2),
      Container(
        width: 18,
        height: 4,
        decoration: BoxDecoration(
          color: color ?? Colors.transparent,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: color == null
                ? EncoreColors.iconFaint
                : EncoreColors.fillStrong,
            width: 0.5,
          ),
        ),
      ),
    ],
  );
}

/// The font's name in its own face, opening the list of fonts.
class _FontButton extends StatelessWidget {
  const _FontButton({
    required this.font,
    required this.open,
    required this.onTap,
    super.key,
  });

  final String font;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: open,
    label: context.l10n.annotationTextFont,
    child: SizedBox(
      height: 36,
      width: 132,
      child: Tap(
        onTap: onTap,
        radius: 9,
        color: open ? EncoreColors.fillActive : EncoreColors.fillRaised,
        child: Padding(
          padding: const EdgeInsets.only(left: 10, right: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  font,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: inkTextStyle(16, Colors.white, InkStyle(font: font)),
                ),
              ),
              AppIcon(
                TablerIcons.chevron_down,
                size: 14,
                color: EncoreColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The size, with - and + either side; a tap on the number opens its
/// slider.
class _SizeStepper extends StatelessWidget {
  const _SizeStepper({
    required this.size,
    required this.sizeKey,
    required this.open,
    required this.onOpen,
    required this.onStep,
  });

  final double size;
  final GlobalKey? sizeKey;
  final bool open;
  final VoidCallback onOpen;
  final ValueChanged<bool> onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    Widget step(bool up) => Tooltip(
      message: up ? l10n.annotationTextLarger : l10n.annotationTextSmaller,
      child: Semantics(
        button: true,
        child: SizedBox(
          width: 30,
          height: 36,
          child: Tap(
            onTap: () => onStep(up),
            radius: 9,
            child: AppIcon(
              up ? TablerIcons.plus : TablerIcons.minus,
              size: 15,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          step(false),
          Semantics(
            button: true,
            expanded: open,
            label: l10n.annotationOptionSize,
            child: SizedBox(
              key: sizeKey,
              width: 38,
              height: 36,
              child: Tap(
                onTap: onOpen,
                radius: 6,
                color: open ? EncoreColors.fillActive : Colors.transparent,
                child: Center(
                  child: Text(
                    NumberFormat('0.#', locale).format(size),
                    style:
                        EncoreText.sans(
                          size: TextSize.body,
                          weight: FontWeight.w600,
                        ).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ),
              ),
            ),
          ),
          step(true),
        ],
      ),
    );
  }
}
