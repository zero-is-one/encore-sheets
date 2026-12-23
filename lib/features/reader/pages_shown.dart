import 'package:material_ui/material_ui.dart';

/// A page on screen: its 0-based number and the context of what's laid
/// over it, whose box is the whole page (also when it's cropped).
typedef ShownPage = ({int page, BuildContext context});

/// The pages laid out on screen, so something dragged off one of them (ink,
/// a stamp, a button) finds the one it's over: the facing page of a spread,
/// or the next one when scrolling. Points are on screen (global pixels).
/// Reads laid out boxes, so ask it from a gesture, not while building.
class PagesShown {
  final _pages = <BuildContext, int>{};

  Iterable<BuildContext> get contexts => _pages.keys;

  void add(BuildContext context, int page) => _pages[context] = page;

  void remove(BuildContext context) => _pages.remove(context);

  /// The page showing at [global], or null between or beside them. Where
  /// two overlap (half-way through a half-page turn), [prefer] wins.
  ShownPage? at(Offset global, {int? prefer}) {
    ShownPage? found;
    for (final MapEntry(key: context, value: page) in _pages.entries) {
      if (!(visibleRect(context)?.contains(global) ?? false)) continue;
      final here = (page: page, context: context);
      if (prefer == null || page == prefer) return here;
      found ??= here;
    }
    return found;
  }

  /// Page [page], if it's on screen.
  ShownPage? of(int page) {
    for (final e in _pages.entries) {
      if (e.value != page || visibleRect(e.key) == null) continue;
      return (page: page, context: e.key);
    }
    return null;
  }

  /// The part of a page that shows: less what its crop and the view around
  /// it cut off. Null when nothing does.
  static Rect? visibleRect(BuildContext context) {
    final box = _boxOf(context);
    if (box == null) return null;
    var shown = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    RenderObject child = box;
    for (var parent = child.parent; parent != null; parent = parent.parent) {
      if (parent.describeApproximatePaintClip(child) case final clip?) {
        shown = shown.intersect(
          MatrixUtils.transformRect(parent.getTransformTo(null), clip),
        );
        if (shown.width <= 0 || shown.height <= 0) return null;
      }
      child = parent;
    }
    return shown;
  }

  /// [global] as a fraction of the page, which may lie outside it.
  static Offset? fractionOn(BuildContext context, Offset global) {
    final box = _boxOf(context);
    if (box == null) return null;
    final p = box.globalToLocal(global);
    return Offset(p.dx / box.size.width, p.dy / box.size.height);
  }

  /// Where [fraction] of the page is on screen.
  static Offset? globalOf(BuildContext context, Offset fraction) {
    final box = _boxOf(context);
    return box?.localToGlobal(
      Offset(fraction.dx * box.size.width, fraction.dy * box.size.height),
    );
  }

  static RenderBox? _boxOf(BuildContext context) {
    if (!context.mounted) return null;
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize && !box.size.isEmpty
        ? box
        : null;
  }
}

/// Counts [child], laid over the whole of page [page], among [pages].
class ShownPageArea extends StatefulWidget {
  const ShownPageArea({
    required this.pages,
    required this.page,
    required this.child,
    super.key,
  });

  final PagesShown? pages;
  final int page;
  final Widget child;

  @override
  State<ShownPageArea> createState() => _ShownPageAreaState();
}

class _ShownPageAreaState extends State<ShownPageArea> {
  @override
  void initState() {
    super.initState();
    widget.pages?.add(context, widget.page);
  }

  @override
  void didUpdateWidget(ShownPageArea old) {
    super.didUpdateWidget(old);
    if (!identical(old.pages, widget.pages)) old.pages?.remove(context);
    widget.pages?.add(context, widget.page);
  }

  @override
  void dispose() {
    widget.pages?.remove(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
