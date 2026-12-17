import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../page_editor_model.dart';
import 'page_drag_stack.dart';
import 'page_thumb.dart';

/// Height of the position number under each page.
const pageTileLabelHeight = 30.0;

/// One page in the grid: tap to select, long-press (or mouse-hold) and drag
/// to move it, with the rest of the selection when it's selected.
class PageTile extends StatefulWidget {
  const PageTile({
    required this.entry,
    required this.position,
    required this.selected,
    required this.thumb,
    required this.width,
    this.aspectOf,
    this.others = const [],
    this.lifted = false,
    this.canDrag = true,
    required this.onTap,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnd,
    this.barLeft = false,
    this.barRight = false,
    super.key,
  });

  final PageEntry entry;

  /// 1-based position shown under the page.
  final int position;
  final bool selected;
  final PageThumbBuilder thumb;
  final PageAspectOf? aspectOf;

  /// Tile width, for the drag feedback.
  final double width;

  /// The pages that move along when this one is dragged.
  final List<PageEntry> others;

  /// Being dragged now, by this tile or along with another.
  final bool lifted;

  /// Off while another tile's drag is under way.
  final bool canDrag;
  final VoidCallback onTap;
  final VoidCallback onDragStarted;

  /// Where the finger is now, on the screen.
  final ValueChanged<Offset> onDragUpdate;

  /// The drag is over, dropped or not.
  final VoidCallback onDragEnd;

  /// Amber insertion bar before / after this page.
  final bool barLeft;
  final bool barRight;

  @override
  State<PageTile> createState() => _PageTileState();
}

class _PageTileState extends State<PageTile>
    with AutomaticKeepAliveClientMixin {
  /// The finger is holding this tile.
  bool _held = false;

  /// The held tile reports the drag, so it has to outlive being scrolled
  /// out of view.
  @override
  bool get wantKeepAlive => _held;

  void _hold(bool held) {
    _held = held;
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        LongPressDraggable<int>(
          data: widget.entry.id,
          delay: const Duration(milliseconds: 250),
          maxSimultaneousDrags: widget.canDrag || _held ? 1 : 0,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          onDragStarted: () {
            _hold(true);
            widget.onDragStarted();
          },
          onDragUpdate: (d) => widget.onDragUpdate(d.globalPosition),
          onDragEnd: (_) {
            _hold(false);
            widget.onDragEnd();
          },
          feedback: PageDragStack(
            held: widget.entry,
            others: widget.others,
            thumb: widget.thumb,
            aspectOf: widget.aspectOf,
            width: widget.width * 0.8,
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: Opacity(opacity: widget.lifted ? 0.3 : 1, child: _page()),
          ),
        ),
        if (widget.barLeft)
          const Positioned(left: -10, top: 0, bottom: 30, child: _Bar()),
        if (widget.barRight)
          const Positioned(right: -10, top: 0, bottom: 30, child: _Bar()),
      ],
    );
  }

  Widget _page() => Column(
    children: [
      Expanded(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: widget.selected
                ? EncoreColors.amber.withValues(alpha: 0.12)
                : Colors.transparent,
            border: Border.all(
              color: widget.selected ? EncoreColors.amber : Colors.transparent,
              width: 2.5,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageThumb(
                entry: widget.entry,
                thumb: widget.thumb,
                aspectOf: widget.aspectOf,
              ),
              if (widget.selected)
                const Positioned(top: 4, right: 4, child: _Check()),
            ],
          ),
        ),
      ),
      SizedBox(
        height: pageTileLabelHeight,
        child: Center(
          child: Text(
            '${widget.position}',
            style: EncoreText.sans(
              size: TextSize.footnote,
              weight: FontWeight.w600,
              color: widget.selected
                  ? EncoreColors.amber
                  : EncoreColors.textTertiary,
            ),
          ),
        ),
      ),
    ],
  );
}

class _Bar extends StatelessWidget {
  const _Bar();

  @override
  Widget build(BuildContext context) => Container(
    width: 4,
    decoration: BoxDecoration(
      color: EncoreColors.amber,
      borderRadius: BorderRadius.circular(2),
      boxShadow: const [BoxShadow(color: Color(0x80F5B841), blurRadius: 8)],
    ),
  );
}

class _Check extends StatelessWidget {
  const _Check();

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: EncoreColors.amber,
      shape: BoxShape.circle,
      border: Border.all(color: EncoreColors.ink, width: 2),
    ),
    child: const Center(
      child: AppIcon(TablerIcons.check, size: 12, color: EncoreColors.ink),
    ),
  );
}
