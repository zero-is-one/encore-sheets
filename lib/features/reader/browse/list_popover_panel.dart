import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'below_header.dart';
import 'floating_header.dart';

/// Frosted, scrolling panel used by the reader's Scores and Setlists
/// popovers: a [header] above a [list] sliver, with [overlays] (menus)
/// stacked on top, and an optional [rail] (the index rail, [railWidth]
/// wide) pinned to the right edge below where the header starts out. Place
/// it with a bounded width reaching the screen's right edge: the panel
/// takes [sizeOf]'s width at the left, and the space beside it lets menus
/// open to the panel's right and still receive taps. An optional [footer]
/// (e.g. the select bar) is pinned to the panel's bottom edge, under the
/// overlays. The header scrolls away with the list and slides back in on
/// any scroll up ([FloatingHeader]); with [pinHeader] it stays put, and
/// only the list between it and the footer scrolls.
class ListPopoverPanel extends StatefulWidget {
  const ListPopoverPanel({
    required this.top,
    required this.header,
    required this.list,
    this.footer,
    this.footerSpace = defaultFooterSpace,
    this.overlays = const [],
    this.controller,
    this.headerController,
    this.rail,
    this.railWidth = 0,
    this.pinHeader = false,
    this.minWidth = 420,
    this.size,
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

  /// Room the list leaves below its last row for the [footer]: by default,
  /// for a bar 56 high.
  final double footerSpace;
  static const defaultFooterSpace = 76.0;
  final ScrollController? controller;

  /// Puts the header away after a jump (see [FloatingHeaderController]).
  final FloatingHeaderController? headerController;
  final Widget? rail;
  final double railWidth;

  /// Keep the header in place while the list scrolls under it.
  final bool pinHeader;

  /// The least width, where the screen has it (see [sizeOf]).
  final double minWidth;

  /// Its width and most height, instead of [sizeOf]'s: for one shown in
  /// another's place.
  final Size? size;

  /// About half the screen wide (never narrower than the header needs),
  /// at most reaching down to just above the bottom edge, or the keyboard while
  /// its search is being typed in.
  static Size sizeOf(
    BuildContext context,
    double top, {
    double minWidth = 420,
  }) {
    final screen = MediaQuery.sizeOf(context);
    final bottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewInsetsOf(context).bottom,
    );
    return Size(
      widthIn(screen.width, minWidth: minWidth),
      math.max(0, screen.height - top - bottom - 16),
    );
  }

  /// [sizeOf]'s width on a screen [screenWidth] wide.
  static double widthIn(double screenWidth, {double minWidth = 420}) =>
      math.min(screenWidth - 24, math.max(screenWidth * 0.55, minWidth));

  @override
  State<ListPopoverPanel> createState() => _ListPopoverPanelState();
}

class _ListPopoverPanelState extends State<ListPopoverPanel> {
  static const _headerTop = 20.0;

  /// The header's height, measured as it is laid out: the rail starts
  /// below it in the same frame.
  final _headerHeight = HeaderHeight();

  @override
  Widget build(BuildContext context) {
    const pad = ListPopoverPanel.pad;
    final size =
        widget.size ??
        ListPopoverPanel.sizeOf(context, widget.top, minWidth: widget.minWidth);
    final rail = widget.rail;
    final header = ReportHeaderHeight(
      into: _headerHeight,
      child: widget.header,
    );
    // Shrink-wrapped: a short list ends the panel under its last row, a
    // long one scrolls inside [sizeOf]'s height.
    Widget scroll(List<Widget> slivers) => CustomScrollView(
      controller: widget.controller,
      shrinkWrap: true,
      slivers: [
        ...slivers,
        if (widget.footer != null)
          SliverToBoxAdapter(child: SizedBox(height: widget.footerSpace)),
      ],
    );
    final panel = Stack(
      children: [
        FrostedPanel(
          padding: EdgeInsets.zero,
          // Amber edge ties it to the amber button that opened it.
          borderColor: EncoreColors.amber.withValues(alpha: 0.45),
          child: widget.pinHeader
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        pad,
                        _headerTop,
                        pad,
                        16,
                      ),
                      child: header,
                    ),
                    Flexible(child: scroll([widget.list])),
                  ],
                )
              : scroll([
                  FloatingHeader(
                    controller: widget.headerController,
                    child: ColoredBox(
                      color: EncoreColors.ink,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          pad,
                          _headerTop,
                          pad,
                          16,
                        ),
                        child: header,
                      ),
                    ),
                  ),
                  widget.list,
                ]),
        ),
        if (widget.footer case final footer?)
          Positioned(left: 10, right: 10, bottom: 10, child: footer),
        // After the panel, so its header is laid out (and measured) first.
        if (rail != null)
          Positioned(
            right: 6,
            width: widget.railWidth,
            top: _headerTop,
            bottom: widget.footer == null ? 16 : widget.footerSpace,
            child: BelowHeader(from: _headerHeight, gap: 8, child: rail),
          ),
      ],
    );
    // Rows pick their layout from the screen width; inside the panel that is
    // the panel's width.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(size: size),
      child: SizedBox(
        // The full height stays, so menus over the panel keep their room;
        // taps below the panel still reach the scrim.
        height: size.height,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              width: size.width,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: size.height),
                child: panel,
              ),
            ),
            ...widget.overlays,
          ],
        ),
      ),
    );
  }
}
