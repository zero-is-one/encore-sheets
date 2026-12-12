import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Draws page [index] (0-based) small.
typedef PageThumbOf = Widget Function(BuildContext context, int index);

/// A row of the score's pages, to pick where a link lands without
/// turning page by page. The [selected] page is outlined; the link's
/// [start] page carries a dot in its [color]. Pages run left to right in
/// every language.
class PageStrip extends StatefulWidget {
  const PageStrip({
    required this.count,
    required this.selected,
    required this.start,
    required this.color,
    required this.thumb,
    required this.onPick,
    super.key,
  });

  final int count;
  final int selected;
  final int start;
  final Color color;
  final PageThumbOf thumb;
  final ValueChanged<int> onPick;

  static const _width = 48.0;
  static const _gap = 10.0;

  @override
  State<PageStrip> createState() => _PageStripState();
}

class _PageStripState extends State<PageStrip> {
  late final _scroll = ScrollController(
    initialScrollOffset:
        (widget.selected - 2).clamp(0, 1 << 20) *
        (PageStrip._width + PageStrip._gap),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: SizedBox(
      height: 92,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        itemCount: widget.count,
        separatorBuilder: (_, _) => const SizedBox(width: PageStrip._gap),
        itemBuilder: (context, i) => _page(context, i),
      ),
    ),
  );

  Widget _page(BuildContext context, int i) {
    final on = i == widget.selected;
    return Tap(
      onTap: () => widget.onPick(i),
      radius: 4,
      child: SizedBox(
        width: PageStrip._width,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: EncoreColors.paperWhite,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(
                        color: on ? EncoreColors.amber : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: widget.thumb(context, i),
                    ),
                  ),
                  if (i == widget.start)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: widget.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${i + 1}',
              style: EncoreText.sans(
                size: TextSize.caption,
                weight: on ? FontWeight.w700 : FontWeight.w500,
                color: on ? EncoreColors.amber : EncoreColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
