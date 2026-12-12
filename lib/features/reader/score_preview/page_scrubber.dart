import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// A bar across the bottom of the preview, one stretch per page: tap,
/// drag, or (with a mouse) move over it to show that page. The amber fill
/// and thumb mark [page]; a bubble over the thumb shows its number.
class PageScrubber extends StatefulWidget {
  const PageScrubber({
    required this.page,
    required this.count,
    required this.onPage,
    super.key,
  });

  /// 0-based.
  final int page;
  final int count;
  final ValueChanged<int> onPage;

  static const height = 56.0;

  @override
  State<PageScrubber> createState() => _PageScrubberState();
}

class _PageScrubberState extends State<PageScrubber> {
  bool _active = false;

  void _at(double x, double width) {
    if (width <= 0 || widget.count < 1) return;
    final p = (x / width * widget.count).floor().clamp(0, widget.count - 1);
    if (p != widget.page) widget.onPage(p);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    slider: true,
    label: context.l10n.detailsPageOf(widget.page + 1, widget.count),
    value: '${widget.page + 1}',
    increasedValue: widget.page < widget.count - 1 ? '${widget.page + 2}' : '',
    decreasedValue: widget.page > 0 ? '${widget.page}' : '',
    onIncrease: widget.page < widget.count - 1
        ? () => widget.onPage(widget.page + 1)
        : null,
    onDecrease: widget.page > 0 ? () => widget.onPage(widget.page - 1) : null,
    child: SizedBox(
      height: PageScrubber.height,
      child: LayoutBuilder(builder: (context, box) => _bar(box.maxWidth)),
    ),
  );

  Widget _bar(double width) {
    final count = widget.count;
    final centre = count == 0 ? 0.0 : (widget.page + 0.5) / count * width;
    void active(bool on) => setState(() => _active = on);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onHover: (e) => _at(e.localPosition.dx, width),
      onEnter: (_) => active(true),
      onExit: (_) => active(false),
      // Pointer events, not gestures: the page follows from the first
      // touch, with no wait to tell a tap from a drag.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          active(true);
          _at(e.localPosition.dx, width);
        },
        onPointerMove: (e) => _at(e.localPosition.dx, width),
        onPointerUp: (_) => active(false),
        onPointerCancel: (_) => active(false),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The track, with a tick between pages when they fit.
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              height: 8,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: EncoreColors.fillActive),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: centre,
                      child: const ColoredBox(color: EncoreColors.amber),
                    ),
                    if (count > 1 && width / count >= 8)
                      for (var i = 1; i < count; i++)
                        Positioned(
                          left: i / count * width - 0.5,
                          top: 0,
                          bottom: 0,
                          width: 1,
                          child: const ColoredBox(
                            color: EncoreColors.scrimLight,
                          ),
                        ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: centre - 9,
              bottom: 9,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: EncoreColors.amber,
                  shape: BoxShape.circle,
                  border: Border.all(color: EncoreColors.ink, width: 3),
                ),
              ),
            ),
            if (_active)
              Positioned(
                left: (centre - 22).clamp(0, (width - 44).clamp(0, width)),
                top: 0,
                child: Container(
                  width: 44,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: EncoreColors.fillActive,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${widget.page + 1}',
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      weight: FontWeight.w600,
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
