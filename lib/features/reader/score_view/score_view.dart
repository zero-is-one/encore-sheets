import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/theme/encore_colors.dart';
import '../reader_models.dart';
import 'hold_ring.dart';
import 'score_page.dart';

/// Shows the score and turns gestures into reader actions:
/// - tap the left/right quarter (or swipe) to turn the page
/// - tap the center to show/hide controls, double-tap it for display options
/// - pinch to zoom; double-tap while zoomed to reset
/// - tap and hold anywhere to annotate
/// In landscape (single page) the page fills the width and scrolls vertically;
/// taps and swipes scroll top-to-bottom and between pages.
class ScoreView extends StatefulWidget {
  const ScoreView({
    required this.document,
    required this.page,
    required this.direction,
    required this.twoUp,
    required this.scrollMode,
    required this.paper,
    required this.prefs,
    required this.enabled,
    required this.onTurn,
    required this.onPastEnd,
    required this.onPageChanged,
    required this.onToggleControls,
    required this.onDisplayOptions,
    required this.onAnnotate,
    super.key,
  });

  final PdfDocument document;

  /// 0-based index of the first visible page.
  final int page;

  /// Direction of the last turn (for the page animation).
  final int direction;
  final bool twoUp;
  final bool scrollMode;
  final Paper paper;
  final ReaderPrefs prefs;

  /// False while annotating or a dialog is open.
  final bool enabled;
  final ValueChanged<int> onTurn;

  /// Scroll mode: a step down at the bottom (+1) or up at the top (-1). In
  /// paged mode [onTurn] gets those turns and checks the bounds itself.
  final ValueChanged<int> onPastEnd;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onToggleControls;
  final VoidCallback onDisplayOptions;
  final VoidCallback onAnnotate;

  @override
  State<ScoreView> createState() => ScoreViewState();
}

class ScoreViewState extends State<ScoreView> {
  final _zoom = TransformationController();
  final _scroll = ScrollController();
  final _ring = HoldRingController();
  Timer? _singleTap;
  DateTime? _lastTap;
  Offset _drag = Offset.zero;
  int _scrollPage = 0;

  int get _pageCount => widget.document.pages.length;
  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;

  @override
  void didUpdateWidget(ScoreView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page || oldWidget.twoUp != widget.twoUp) {
      _zoom.value = Matrix4.identity();
    }
    if (widget.scrollMode && widget.page != _scrollPage && _scroll.hasClients) {
      _scrollPage = widget.page;
      _scroll.animateTo(
        _pageTop(widget.page),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _singleTap?.cancel();
    _zoom.dispose();
    _scroll.dispose();
    _ring.dispose();
    super.dispose();
  }

  /// Next/previous step: a page in paged mode, a screenful in scroll mode.
  void step(int dir) {
    if (!widget.scrollMode) {
      widget.onTurn(dir);
      return;
    }
    final viewport = _scroll.position.viewportDimension;
    final max = _scroll.position.maxScrollExtent;
    if (dir > 0 ? _scroll.offset >= max - 1 : _scroll.offset <= 1) {
      widget.onPastEnd(dir);
      return;
    }
    final target = (_scroll.offset + dir * viewport * 0.85).clamp(0.0, max);
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  double _pageHeight() =>
      MediaQuery.sizeOf(context).width / ScorePage.aspectRatio + 12;
  double _pageTop(int page) => page * _pageHeight();

  void _onTapUp(TapUpDetails d, double width) {
    if (!widget.enabled) return;
    final x = d.localPosition.dx / width;
    final now = DateTime.now();
    final isDouble =
        _lastTap != null &&
        now.difference(_lastTap!) < const Duration(milliseconds: 300);
    if (_zoomed) {
      // Double-tap while zoomed returns to normal size.
      _lastTap = isDouble ? null : now;
      if (isDouble) setState(() => _zoom.value = Matrix4.identity());
      return;
    }
    if (widget.prefs.tapZones && x < 0.25) return step(-1);
    if (widget.prefs.tapZones && x > 0.75) return step(1);
    if (isDouble) {
      _singleTap?.cancel();
      _lastTap = null;
      widget.onDisplayOptions();
      return;
    }
    _lastTap = now;
    _singleTap = Timer(
      const Duration(milliseconds: 300),
      widget.onToggleControls,
    );
  }

  void _onSwipe(Offset delta) {
    if (!widget.enabled || !widget.prefs.swipe) return;
    if (delta.dx.abs() > 50 && delta.dx.abs() > delta.dy.abs()) {
      final dir = delta.dx < 0 ? 1 : -1;
      if (widget.scrollMode) {
        final target = (_scrollPage + dir).clamp(0, _pageCount - 1);
        widget.onPageChanged(target);
      } else {
        widget.onTurn(dir);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => Listener(
        onPointerDown: (e) {
          if (widget.enabled && widget.prefs.holdToAnnotate) {
            _ring.show(e.localPosition);
          }
        },
        onPointerMove: (e) => _ring.moved(e.localPosition),
        onPointerUp: (_) => _ring.hide(),
        onPointerCancel: (_) => _ring.hide(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _onTapUp(d, box.maxWidth),
          onLongPress: widget.enabled && widget.prefs.holdToAnnotate
              ? () {
                  _ring.hide();
                  widget.onAnnotate();
                }
              : null,
          child: Stack(
            children: [
              Positioned.fill(
                child: widget.scrollMode ? _scrollView() : _pagedView(),
              ),
              Positioned.fill(child: HoldRing(controller: _ring)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scrollView() {
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) {
        final viewport = n.metrics.viewportDimension;
        final p = ((n.metrics.pixels + viewport / 3) / _pageHeight())
            .floor()
            .clamp(0, _pageCount - 1);
        if (p != _scrollPage) {
          _scrollPage = p;
          widget.onPageChanged(p);
        }
        return false;
      },
      child: GestureDetector(
        // Fling velocity (px/s) scaled into the same threshold as drag distance.
        onHorizontalDragEnd: (d) =>
            _onSwipe(Offset((d.primaryVelocity ?? 0) / 10, 0)),
        child: ColoredBox(
          color: EncoreColors.stage,
          child: ListView.separated(
            controller: _scroll,
            // Start below the reader toolbar and end above the seek bar.
            padding: EdgeInsets.only(
              top: 56 + MediaQuery.paddingOf(context).top,
              bottom: 80,
            ),
            itemCount: _pageCount,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => ScorePage(
              document: widget.document,
              pageNumber: i + 1,
              paper: widget.paper,
            ),
          ),
        ),
      ),
    );
  }

  Widget _pagedView() {
    final pages = [
      for (
        var p = widget.page;
        p < widget.page + (widget.twoUp ? 2 : 1) && p < _pageCount;
        p++
      )
        p,
    ];
    final content = widget.twoUp
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 20,
              children: [
                for (final p in pages)
                  Flexible(
                    child: ScorePage(
                      document: widget.document,
                      pageNumber: p + 1,
                      paper: widget.paper,
                      shadow: true,
                    ),
                  ),
              ],
            ),
          )
        : Center(
            child: ScorePage(
              document: widget.document,
              pageNumber: pages.first + 1,
              paper: widget.paper,
            ),
          );
    return ColoredBox(
      color: widget.twoUp ? EncoreColors.stage : widget.paper.color,
      child: InteractiveViewer(
        transformationController: _zoom,
        maxScale: 4,
        panEnabled: _zoomed,
        onInteractionStart: (_) => _drag = Offset.zero,
        onInteractionUpdate: (d) {
          if (d.pointerCount == 1 && !_zoomed) _drag += d.focalPointDelta;
          setState(() {}); // refresh panEnabled when the zoom changes
        },
        onInteractionEnd: (_) {
          if (!_zoomed) _onSwipe(_drag);
          _drag = Offset.zero;
        },
        child: TweenAnimationBuilder<double>(
          key: ValueKey('${widget.page}-${widget.twoUp}'),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 240),
          curve: const Cubic(0.2, 0.8, 0.2, 1),
          builder: (context, t, child) => Opacity(
            opacity: 0.35 + 0.65 * t,
            child: Transform.translate(
              offset: Offset(widget.direction * 28 * (1 - t), 0),
              child: child,
            ),
          ),
          child: content,
        ),
      ),
    );
  }
}
