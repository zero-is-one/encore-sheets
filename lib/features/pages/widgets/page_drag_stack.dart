import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../page_editor_model.dart';
import 'page_thumb.dart';

/// Most pages drawn in the stack, however many are being dragged.
const _maxShown = 3;

/// The pages lifted under the finger, centered on it: [held] on top, the
/// edges of the [others] behind it, and how many there are in all.
class PageDragStack extends StatelessWidget {
  const PageDragStack({
    required this.held,
    required this.thumb,
    required this.width,
    this.others = const [],
    this.aspectOf,
    super.key,
  });

  /// The page that was grabbed.
  final PageEntry held;

  /// The pages moving along with it.
  final List<PageEntry> others;
  final PageThumbBuilder thumb;
  final PageAspectOf? aspectOf;

  /// Width of one page.
  final double width;

  @override
  Widget build(BuildContext context) {
    final behind = others.take(_maxShown - 1).toList();
    return FractionalTranslation(
      translation: const Offset(-0.5, -0.5),
      child: SizedBox(
        width: width,
        height: width / pageTileAspect,
        child: Material(
          color: Colors.transparent,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              for (final (i, entry) in behind.indexed.toList().reversed)
                Transform.translate(
                  offset: Offset(8.0 * (i + 1), 6.0 * (i + 1)),
                  child: _page(entry, 0.04 + 0.05 * (i + 1)),
                ),
              _page(held, 0.04),
              if (others.isNotEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  top: -16,
                  child: Center(child: _Count(others.length + 1)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(PageEntry entry, double angle) => Transform.rotate(
    angle: angle,
    child: PageThumb(entry: entry, thumb: thumb, aspectOf: aspectOf),
  );
}

/// "4 pages", above the stack where the finger doesn't cover it.
class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: EncoreColors.amber,
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [
        BoxShadow(color: EncoreColors.shadowDrag, blurRadius: 8),
      ],
    ),
    child: Text(
      context.l10n.commonPageCount(count),
      maxLines: 1,
      style: EncoreText.sans(
        size: TextSize.footnote,
        weight: FontWeight.w600,
        color: EncoreColors.ink,
      ),
    ),
  );
}
