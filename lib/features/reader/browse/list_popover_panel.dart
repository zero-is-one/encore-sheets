import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/encore_widgets.dart';

/// Frosted, scrolling panel used by the reader's Scores and Setlists
/// popovers: a [header] above a [list] sliver, with [overlays] (menus)
/// stacked on top. Place it with a bounded width reaching the screen's right
/// edge: the panel takes [sizeOf]'s width at the left, and the space beside
/// it lets menus open to the panel's right and still receive taps.
class ListPopoverPanel extends StatelessWidget {
  const ListPopoverPanel({
    required this.top,
    required this.header,
    required this.list,
    this.overlays = const [],
    super.key,
  });

  /// Horizontal padding inside the panel.
  static const pad = 16.0;

  /// Distance from the top of the screen to the panel.
  final double top;
  final Widget header;
  final Widget list;
  final List<Widget> overlays;

  /// About half the screen wide (never narrower than the header needs),
  /// reaching down to just above the bottom edge.
  static Size sizeOf(BuildContext context, double top) {
    final media = MediaQuery.of(context);
    final width = math.min(
      media.size.width - 24,
      math.max(media.size.width * 0.55, 420.0),
    );
    return Size(width, media.size.height - top - media.padding.bottom - 16);
  }

  @override
  Widget build(BuildContext context) {
    final size = sizeOf(context, top);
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
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(pad, 20, pad, 16),
                      sliver: SliverToBoxAdapter(child: header),
                    ),
                    list,
                  ],
                ),
              ),
            ),
            ...overlays,
          ],
        ),
      ),
    );
  }
}
