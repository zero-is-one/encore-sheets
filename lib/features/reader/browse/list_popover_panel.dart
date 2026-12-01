import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Frosted, scrolling panel used by the reader's Scores and Setlists
/// popovers: a [header] above a [list] sliver, with [overlays] (menus)
/// stacked on top, and an optional [rail] (the index rail, [railWidth]
/// wide) pinned to the right edge below where the header starts out. Place
/// it with a bounded width reaching the screen's right edge: the panel
/// takes [sizeOf]'s width at the left, and the space beside it lets menus
/// open to the panel's right and still receive taps. An optional [footer]
/// (e.g. the select bar) is pinned to the panel's bottom edge, under the
/// overlays.
class ListPopoverPanel extends StatefulWidget {
  const ListPopoverPanel({
    required this.top,
    required this.header,
    required this.list,
    this.footer,
    this.overlays = const [],
    this.controller,
    this.rail,
    this.railWidth = 0,
    super.key,
  });

  /// Horizontal padding inside the panel.
  static const pad = 16.0;

  /// Distance from the top of the screen to the panel.
  final double top;
  final Widget header;
  final Widget list;
  final Widget? footer;
  final List<Widget> overlays;

  /// Room the list leaves below its last row for the [footer].
  static const footerSpace = 76.0;
  final ScrollController? controller;
  final Widget? rail;
  final double railWidth;

  /// About half the screen wide (never narrower than the header needs),
  /// reaching down to just above the bottom edge, or the keyboard while
  /// its search is being typed in.
  static Size sizeOf(BuildContext context, double top) {
    final media = MediaQuery.of(context);
    final width = math.min(
      media.size.width - 24,
      math.max(media.size.width * 0.55, 420.0),
    );
    final bottom = math.max(media.padding.bottom, media.viewInsets.bottom);
    return Size(width, math.max(0, media.size.height - top - bottom - 16));
  }

  @override
  State<ListPopoverPanel> createState() => _ListPopoverPanelState();
}

class _ListPopoverPanelState extends State<ListPopoverPanel> {
  static const _headerTop = 20.0;
  final _headerKey = GlobalKey();

  /// The header's height, measured after layout: the rail starts below it.
  double? _headerHeight;

  void _measureHeader() {
    final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (!mounted || box == null || !box.hasSize) return;
    if (box.size.height != _headerHeight) {
      setState(() => _headerHeight = box.size.height);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pad = ListPopoverPanel.pad;
    final size = ListPopoverPanel.sizeOf(context, widget.top);
    final rail = widget.rail;
    final headerHeight = _headerHeight;
    if (rail != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureHeader());
    }
    // Rows pick their layout from the screen width; inside the panel that is
    // the panel's width.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(size: size),
      child: SizedBox(
        height: size.height,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: size.width,
              child: FrostedPanel(
                padding: EdgeInsets.zero,
                // Amber edge ties it to the amber button that opened it.
                borderColor: EncoreColors.amber.withValues(alpha: 0.45),
                child: CustomScrollView(
                  controller: widget.controller,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        pad,
                        _headerTop,
                        pad,
                        16,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: KeyedSubtree(
                          key: _headerKey,
                          child: widget.header,
                        ),
                      ),
                    ),
                    widget.list,
                    if (widget.footer != null)
                      const SliverToBoxAdapter(
                        child: SizedBox(height: ListPopoverPanel.footerSpace),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.footer case final footer?)
              Positioned(
                left: 10,
                width: size.width - 20,
                bottom: 10,
                child: footer,
              ),
            if (rail != null && headerHeight != null)
              Positioned(
                left: size.width - widget.railWidth - 6,
                width: widget.railWidth,
                top: _headerTop + headerHeight + 8,
                bottom: widget.footer == null
                    ? 16
                    : ListPopoverPanel.footerSpace,
                child: rail,
              ),
            ...widget.overlays,
          ],
        ),
      ),
    );
  }
}
