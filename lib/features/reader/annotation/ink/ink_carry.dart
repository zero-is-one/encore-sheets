import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../pages_shown.dart';
import '../annotation_session.dart';
import 'ink_model.dart';
import 'ink_page_space.dart';
import 'ink_painter.dart';

/// Ink being dragged on page [from], for the other pages showing to draw
/// as it comes over them (page [from] draws its own).
@immutable
class CarriedInk {
  const CarriedInk({
    required this.from,
    required this.items,
    required this.aspect,
    required this.grip,
    required this.at,
    this.faint = false,
  });

  final int from;

  /// The ink where it was picked up, on page [from] of shape [aspect].
  final List<InkItem> items;
  final double aspect;

  /// A point of the ink (a fraction of page [from]), and where that point
  /// has been dragged to on screen.
  final Offset grip;
  final Offset at;

  /// A stamp not placed yet: see-through.
  final bool faint;

  /// How far [items], put on a page of [aspect] as they are, move for
  /// their grip to be at [on] there.
  Offset by(double aspect, Offset on) =>
      on - Offset(grip.dx, grip.dy * aspect / this.aspect);
}

/// Follows a drag of ink on one page: shows it on the others
/// ([AnnotationSession.carried]) and knows which it would land on.
class InkCarrier {
  CarriedInk? _now;
  ShownPage? _over;

  /// The page it would land on, or null while that's the one it's from.
  ShownPage? get over => _over;

  /// What was last carried, where it was picked up.
  List<InkItem> get items => _now?.items ?? const [];

  /// [now] is where it has come; its middle is at [middle] on screen. The
  /// page under that is where it lands; between pages, the last one.
  void move(AnnotationSession s, CarriedInk now, Offset middle) {
    _now = now;
    final on = s.pageScales.at(middle, prefer: _over?.page ?? now.from);
    if (on != null) _over = on.page == now.from ? null : on;
    s.carried.value = now;
  }

  /// The drag is over. The page it lands on, and [items] (what was
  /// dragged) as they are there; null when it stays on its own page.
  ({int page, List<InkItem> items})? end(
    AnnotationSession s,
    ScoreInk ink,
    List<InkItem> items,
  ) {
    final (now, over) = (_now, _over);
    _now = null;
    _over = null;
    if (now == null) return null;
    s.carried.value = null;
    if (over == null || items.isEmpty) return null;
    final on = PagesShown.fractionOn(over.context, now.at);
    if (on == null) return null;
    final aspect = ink.aspectOn(over.page);
    final by = now.by(aspect, on);
    return (
      page: over.page,
      items: inkOnPage([
        for (final i in inkBetween(items, now.aspect, aspect)) i.moved(by),
      ], aspect),
    );
  }

  /// The page it's from goes, while the tree is being taken down.
  void drop(AnnotationSession s) {
    final now = _now;
    _now = null;
    _over = null;
    if (now == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(s.carried.value, now)) s.carried.value = null;
    });
  }
}

/// Over page [page]: ink dragged from another page, where it comes over
/// this one.
class CarriedInkLayer extends StatefulWidget {
  const CarriedInkLayer({
    required this.session,
    required this.ink,
    required this.page,
    super.key,
  });

  final AnnotationSession session;
  final ScoreInk ink;
  final int page;

  @override
  State<CarriedInkLayer> createState() => _CarriedInkLayerState();
}

class _CarriedInkLayerState extends State<CarriedInkLayer> {
  CarriedInk? _shown;
  Offset _by = Offset.zero;

  /// The ink in this page's shape, kept while the same ink is dragged.
  List<InkItem> _items = const [];

  late ValueNotifier<CarriedInk?> _carried;

  @override
  void initState() {
    super.initState();
    _carried = widget.session.carried..addListener(_moved);
  }

  @override
  void didUpdateWidget(CarriedInkLayer old) {
    super.didUpdateWidget(old);
    if (identical(old.session, widget.session)) return;
    _carried.removeListener(_moved);
    _carried = widget.session.carried..addListener(_moved);
  }

  @override
  void dispose() {
    _carried.removeListener(_moved);
    super.dispose();
  }

  void _moved() {
    final now = _carried.value;
    final on = now == null || now.from == widget.page
        ? null
        : PagesShown.fractionOn(context, now.at);
    if (now == null || on == null) {
      if (_shown != null) setState(() => _shown = null);
      return;
    }
    final aspect = widget.ink.aspectOn(widget.page);
    setState(() {
      if (!listEquals(_shown?.items, now.items)) {
        _items = inkBetween(now.items, now.aspect, aspect);
      }
      _shown = now;
      _by = now.by(aspect, on);
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = _shown;
    return IgnorePointer(
      child: SizedBox.expand(
        child: now == null
            ? null
            : Opacity(
                opacity: now.faint ? 0.55 : 1,
                child: CustomPaint(
                  painter: CarriedInkPainter(
                    InkPainter(
                      items: _items,
                      tone: widget.session.tone,
                      outlined: !now.faint,
                    ),
                    _by,
                  ),
                ),
              ),
      ),
    );
  }
}

/// [ink] moved by [by] (page fractions).
class CarriedInkPainter extends CustomPainter {
  const CarriedInkPainter(this.ink, this.by);

  final InkPainter ink;
  final Offset by;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(by.dx * size.width, by.dy * size.height);
    ink.paint(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CarriedInkPainter old) =>
      old.by != by || ink.shouldRepaint(old.ink);
}
