import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/theme/encore_colors.dart';
import '../marks/pasted_music_layer.dart';
import '../reader_models.dart';
import '../settings/app_prefs.dart';
import '../settings/general_settings.dart';
import 'hold_ring.dart';
import 'score_page.dart';
import 'tap_burst.dart';
import 'tap_zones.dart';
import 'unlock_ring.dart';

part 'score_view_layouts.dart';
part 'score_view_pieces.dart';
part 'score_view_swipe.dart';
part 'score_view_taps.dart';

/// Shows the score and turns gestures into reader actions:
/// - tap a zone of the page (left edge, centre, right edge: see
///   [ReaderPrefs]) for its action, by default previous / show or hide
///   controls / next; with corner shortcuts on and the controls hidden,
///   the top corners run their shortcut ([onCorner])
/// - swipe to turn the page; double-tap the centre for display options
/// - pinch to zoom; double-tap while zoomed to reset
/// - tap and hold anywhere to annotate
/// In [performing] mode only edge taps, swipes and keys turn pages: no
/// zoom, no controls, no annotating. Holding two fingers still fills a
/// ring and unlocks ([onUnlock]); tapping the centre over and over calls
/// [onLockedTaps], to show how.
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
    this.performing = false,
    this.controlsHidden = false,
    this.pageOverlay,
    this.onCorner,
    this.onUnlock,
    this.onLockedTaps,
    this.reflow,
    this.pageCrop,
    this.onStylusMarkup,
    this.previousPiece,
    this.nextPiece,
    this.onSwipedPast,
    this.still = false,
    super.key,
  });

  /// The setlist pieces before and after this score. Swiping past the
  /// first or last page pulls them in beside it, as more pages of the same
  /// score, and letting go there calls [onSwipedPast] with the direction.
  final ScoreNeighbour? previousPiece;
  final ScoreNeighbour? nextPiece;
  final ValueChanged<int>? onSwipedPast;

  /// Arrived by a swipe from the neighbouring piece: the page is already in
  /// place, so it shows without a turn animation.
  final bool still;

  /// Markup was started by the stylus touching the page.
  final VoidCallback? onStylusMarkup;

  /// Each page's crop and straightening (0-based page), if any.
  final ({Rect? rect, double angle}) Function(int page)? pageCrop;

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
  final bool performing;

  /// The reader's controls are hidden (corner shortcuts only act then).
  final bool controlsHidden;

  /// Drawn over each page (0-based index), inside its bounds.
  final Widget Function(int page)? pageOverlay;
  final ValueChanged<CornerAction>? onCorner;
  final VoidCallback? onUnlock;

  /// Several quick taps on the centre while [performing].
  final VoidCallback? onLockedTaps;

  /// Reflow systems: these regions (page and page fractions) shown one
  /// after another, each enlarged to the width; null shows whole pages.
  /// [scrollMode] should be on with it.
  final List<({int page, Rect rect})>? reflow;

  @override
  State<ScoreView> createState() => ScoreViewState();
}

class ScoreViewState extends State<ScoreView>
    with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  final _scroll = ScrollController();
  final _ring = HoldRingController();
  final _unlock = UnlockRingController();
  final _burst = TapBurst();
  Timer? _singleTap;
  DateTime? _lastTap;
  Offset _drag = Offset.zero;
  int _scrollPage = 0;

  /// Paged swipe: how far the page is pulled sideways; [_settle] animates
  /// it on release. [_swipeAxis]: 0 undecided, 1 sideways, -1 up or down.
  double _swipeDx = 0;
  late final AnimationController _settle = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => setState(() => _swipeDx = _settle.value));
  int _swipeAxis = 0;

  /// The page a swipe just turned to (shown without a turn animation).
  int? _dragTurnPage;

  int get _pageCount => widget.document.pages.length;

  /// Pages in the score (for timed page turns).
  int get pageCount => _pageCount;
  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;
  bool get _canHold =>
      widget.enabled && widget.prefs.holdToAnnotate && !widget.performing;

  @override
  void initState() {
    super.initState();
    // Opened on a remembered page: start the scroll view there.
    _scrollPage = widget.page;
    if (widget.still) _dragTurnPage = widget.page;
    if (widget.page > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.scrollMode && _scroll.hasClients) {
          _scroll.jumpTo(
            _pageTop(widget.page).clamp(0, _scroll.position.maxScrollExtent),
          );
        }
      });
    }
  }

  @override
  void didUpdateWidget(ScoreView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page ||
        oldWidget.twoUp != widget.twoUp ||
        widget.performing) {
      _zoom.value = Matrix4.identity();
    }
    if (oldWidget.page != widget.page && widget.page != _dragTurnPage) {
      _dragTurnPage = null;
      _settle.stop();
      _swipeDx = 0;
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
    _settle.dispose();
    _scroll.dispose();
    _ring.dispose();
    _unlock.dispose();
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

  /// Automatic scrolling: moves the pages up by [fraction] of the screen.
  /// False once the end is reached (or when not in scroll mode).
  bool scrollBy(double fraction) {
    if (!widget.scrollMode || !_scroll.hasClients) return false;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 1) return false;
    _scroll.jumpTo(
      (p.pixels + p.viewportDimension * fraction).clamp(0.0, p.maxScrollExtent),
    );
    return true;
  }

  double _pageHeight() =>
      MediaQuery.sizeOf(context).width / ScorePage.aspectRatio + 12;
  double _pageTop(int page) => page * _pageHeight();

  /// Music never flips: in a right-to-left app (Arabic, Hebrew) the score
  /// still reads left to right. The two-up Row, the page animations and
  /// everything drawn on a page stay left-to-right, and tap zones and
  /// swipes go by the physical side of the screen (see [hitZone]).
  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.ltr, child: _gestures());
  }

  Widget _gestures() {
    return LayoutBuilder(
      builder: (context, box) => Listener(
        onPointerDown: (e) {
          // Settings › Stylus › Start marking up on touch.
          if (e.kind == PointerDeviceKind.stylus &&
              widget.enabled &&
              !widget.performing &&
              StylusPrefs.shared.startOnTouch) {
            widget.onAnnotate();
            widget.onStylusMarkup?.call();
            return;
          }
          if (_canHold) _ring.show(e.localPosition);
          if (widget.performing) _unlock.down(e.pointer, e.localPosition);
        },
        onPointerMove: (e) => _ring.moved(e.localPosition),
        onPointerUp: (e) {
          _ring.hide();
          _unlock.up(e.pointer);
        },
        onPointerCancel: (e) {
          _ring.hide();
          _unlock.up(e.pointer);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _onTapUp(d, box.biggest),
          onLongPress: _canHold
              ? () {
                  _ring.hide();
                  widget.onAnnotate();
                }
              : null,
          child: Stack(
            children: [
              Positioned.fill(
                child: widget.reflow != null
                    ? _reflowView(widget.reflow!)
                    : widget.scrollMode
                    ? _scrollView()
                    : _pagedView(),
              ),
              Positioned.fill(child: HoldRing(controller: _ring)),
              Positioned.fill(
                child: UnlockRing(
                  controller: _unlock,
                  onUnlock: () => widget.onUnlock?.call(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _refresh() => setState(() {});
}
