import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'display_rows.dart';

/// A labelled group on the Display card: a small caps heading above
/// [child].
class DisplayGroup extends StatelessWidget {
  const DisplayGroup({
    required this.label,
    required this.child,
    this.status,
    this.action,
    super.key,
  });

  final String label;
  final Widget child;

  /// On a score's own card: whether it overrides this group, after the
  /// label, and a link at the end of the line.
  final Widget? status;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: displayHeadingHeight,
          child: Row(
            children: [
              Text(label, style: EncoreText.label(size: 11)),
              if (status case final s?) ...[const SizedBox(width: 8), s],
              const Spacer(),
              ?action,
            ],
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

/// Equal-width [DisplayChoice]s in a row.
class DisplayChoices extends StatelessWidget {
  const DisplayChoices({required this.children, super.key});

  final List<DisplayChoice> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final c in children) Expanded(child: c)],
    );
  }
}

/// A tile with a picture (an icon or a [PageDiagram]) over a label; amber
/// with an outline when [on].
class DisplayChoice extends StatelessWidget {
  const DisplayChoice({
    required this.label,
    required this.on,
    required this.onTap,
    this.icon,
    this.diagram,
    super.key,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  final PageShape? diagram;

  @override
  Widget build(BuildContext context) {
    final fg = on ? EncoreColors.amber : EncoreColors.white(0.8);
    return Semantics(
      button: true,
      selected: on,
      child: Tap(
        onTap: onTap,
        radius: 12,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.white(0.06),
        border: Border.all(
          color: on
              ? EncoreColors.amber.withValues(alpha: 0.5)
              : Colors.transparent,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
          child: Column(
            children: [
              if (diagram case final d?)
                PageDiagram(shape: d, on: on)
              else if (icon case final i?)
                AppIcon(i, size: 18, color: fg),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 12,
                  weight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a [PageDiagram] draws.
enum PageShape {
  /// One page.
  single,

  /// Two pages side by side.
  twoUp,

  /// Pages stacked in a strip, running off the bottom.
  scroll,

  /// Systems end to end in one line, running off the right.
  reflow,
}

/// A small picture of how pages sit on the screen, for the view choices.
class PageDiagram extends StatelessWidget {
  const PageDiagram({required this.shape, required this.on, super.key});

  final PageShape shape;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final ink = on ? EncoreColors.amber : EncoreColors.white(0.6);
    Widget page(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(2),
      ),
    );
    final Widget pages = switch (shape) {
      PageShape.single => page(22, 32),
      PageShape.twoUp => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [page(18, 28), page(18, 28)],
      ),
      // The second page runs past the bottom edge (clipped by the Stack).
      PageShape.scroll => SizedBox(
        width: 22,
        height: 40,
        child: Stack(
          children: [
            Positioned(top: 4, child: page(22, 20)),
            Positioned(top: 27, child: page(22, 20)),
          ],
        ),
      ),
      // Systems end to end in one line, running off the right edge.
      PageShape.reflow => SizedBox(
        width: 56,
        height: 14,
        child: Stack(
          children: [
            Positioned(left: 6, child: page(26, 14)),
            Positioned(left: 36, child: page(26, 14)),
          ],
        ),
      ),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 56,
        height: 40,
        color: on
            ? Colors.black.withValues(alpha: 0.14)
            : EncoreColors.white(0.06),
        alignment: Alignment.center,
        child: pages,
      ),
    );
  }
}
