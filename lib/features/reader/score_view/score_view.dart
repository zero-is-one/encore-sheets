import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/motion.dart';
import '../../../core/pdf/page_renders.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/pdf/page_sharpness.dart';
import '../../../core/theme/encore_colors.dart';
import '../reader_gestures.dart';
import '../reader_models.dart';
import '../settings/app_prefs.dart';
import '../settings/general_settings.dart';
import 'finger_taps.dart';
import 'half_spread.dart';
import 'hold_ring.dart';
import 'page_motion.dart';
import 'page_turn_math.dart';
import 'reflow_layout.dart';
import 'reflow_strip.dart';
import 'score_layout.dart';
import 'score_page.dart';
import 'scroll_page_demand.dart';
import 'scroll_pages.dart';
import 'scroll_run.dart';
import 'spread_row.dart';
import 'tap_burst.dart';
import 'tap_zones.dart';
import 'turn_motion.dart';
import 'unlock_ring.dart';

part 'score_view_ahead.dart';
part 'score_view_drag.dart';
part 'score_view_fingers.dart';
part 'score_view_layouts.dart';
part 'score_view_pan.dart';
part 'score_view_pieces.dart';
part 'score_view_scroll.dart';
part 'score_view_run.dart';
part 'score_view_spot.dart';
part 'score_view_steps.dart';
part 'score_view_swipe.dart';
part 'score_view_taps.dart';
part 'score_view_wheel.dart';
part 'score_view_widget.dart';
part 'score_view_zoom.dart';

class ScoreViewState extends State<ScoreView> with TickerProviderStateMixin {
  final _zoom = TransformationController();
  late final _PageScrollController _scroll = _PageScrollController(
    () => widget.page > 0 && widget.reflow == null && _scrollSize != null
        ? _pageTop(widget.page)
        : 0,
  );
  var _strip = GlobalKey<ReflowStripState>();
  final _ring = HoldRingController();
  final _unlock = UnlockRingController();
  final _burst = TapBurst();
  final _fingerTaps = FingerTaps();

  /// A two-finger tap on a zoomed page, waiting to see if a second one
  /// follows ([_MultiTaps]).
  Timer? _twoTap;

  /// Several fingers resting on the page, on their way to a hold.
  Timer? _multiHold;
  Offset _drag = Offset.zero;

  /// The mouse wheel's last turn and last move of a page ([_Wheel]).
  DateTime _wheelTurned = DateTime(0);
  DateTime _wheelMoved = DateTime(0);

  /// Fingers on the screen. One finger never moves a zoomed page through
  /// the zoom: up or down it pans it ([_VerticalPan]), sideways it turns.
  /// Two move (and zoom) it any way. A mouse or trackpad still drags.
  int _fingers = 0;

  /// This drag is panning a zoomed page up or down ([_VerticalPan]), and
  /// [_coast] carries it on after the finger lifts.
  bool _panning = false;
  late final AnimationController _coast = AnimationController.unbounded(
    vsync: this,
  )..addListener(_coastTick);

  /// A turn moving a tall page up or down ([_Zoom._stepTallPage]): from
  /// and to which translation, as [_tallStep] runs.
  ({double from, double to})? _tallMove;
  late final AnimationController _tallStep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(_tallStepTick);
  int _scrollPage = 0;
  Size? _scrollSize;

  /// Where the pages sit in the scrolling list, for the widget it was
  /// worked out for ([_Scroll._pages]).
  ({PdfDocument document, Object? revision, ScrollPages pages})?
  _scrollPagesCache;
  double? _scrollTarget;

  /// A turn or automatic scrolling is moving the list ([movesOn]).
  bool _movingOn = false;

  /// The page the list was last sent to ([_Run._scrollReading]).
  int? _scrollAsked;
  int _scrollRevision = 0;
  bool _drawAheadScheduled = false;

  /// Scroll view through a setlist ([_Run]): the piece the list's offsets
  /// count from, the run worked out for the widget it was built for, the
  /// piece scrolled into while the reader moves on to it, and a move of
  /// the anchor waiting for the scrolling to let go.
  int? _runAnchor;
  ({
    ScoreView widget,
    ScrollPages own,
    double width,
    int anchor,
    ScrollRun run,
    Map<int, ScoreNeighbour> shown,
    Set<int> blank,
  })?
  _runCache;
  int? _scrollingInto;

  /// The piece under the reading line, not open yet ([_Run._readPending]).
  int? _runPending;
  bool _reanchorDue = false;

  /// This drag's pull past the list's end, and whether it has moved on.
  double _pulled = 0;
  bool _pullMoved = false;

  /// Paged swipe: how far the page is pulled sideways; [_settle] animates
  /// it on release. [_swipeAxis]: 0 undecided, 1 sideways, -1 up or down.
  /// Only the sliding sheets listen to it ([_Swipe._swipeStrip]): moving
  /// them never builds the pages again.
  final _slide = ValueNotifier<double>(0);

  /// Where the sheets were when this swipe began.
  double _swipeFrom = 0;

  double get _swipeDx => _slide.value * _swipeSpan;
  set _swipeDx(double dx) => _slide.value = dx / _swipeSpan;
  late final AnimationController _settle = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => _slide.value = _settle.value);
  int _swipeAxis = 0;

  /// The finger (or mouse button) a paged swipe follows ([_Drag]): where
  /// it went down and last was, how fast it's going, and whether it has
  /// moved far enough to be a swipe. [_pointerGesture]: the gesture came
  /// from a pointer going down (not a trackpad's pan), so the zoom's
  /// gesture callbacks leave the swipe alone.
  int? _dragPointer;
  Offset _dragFrom = Offset.zero;
  Offset _dragLast = Offset.zero;
  VelocityTracker? _dragVelocity;

  /// A finger watched for a very fast swipe while annotating or scrolling
  /// ([_FastSwipe]): where it went down and how fast it's going.
  ({int pointer, Offset from, VelocityTracker speed})? _fast;
  bool _swipeEngaged = false;
  bool _pointerGesture = false;

  /// Whether the zoom was last built letting a page be panned, and a tick
  /// that builds only the zoom again when that should change.
  bool _panShown = false;
  final _panTick = ValueNotifier<int>(0);

  /// How sharp the page showing is drawn ([PageSharpness]); the pages beside
  /// it are drawn at their own zoom's, given outright ([_fitSharpness]).
  final _sharp = ValueNotifier<double>(1);
  final _fitSharpness = ValueNotifier<double>(1);

  /// The running slide's destination. A null page is a setlist boundary.
  ({int dir, int? page})? _pendingSlide;
  int _settleRevision = 0;

  bool _awaitingPiece = false;
  final _queuedSteps = <int>[];
  final _travelClock = Stopwatch()..start();
  int _lastTurnMs = -10000;
  int _travel = 1;
  bool _rapid = false;
  double? _queuedSwipeEnd;

  /// The page a swipe just turned to (shown without a turn animation).
  int? _dragTurnPage;

  /// A turn's animation ([_Transitions]): runs once for each spread turned
  /// to, complete (1) otherwise. [_turnShown] is the spread it last ran for.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    value: 1,
  );
  late final _turnCurve = CurvedAnimation(
    parent: _turn,
    curve: const Cubic(0.2, 0.8, 0.2, 1),
  );
  (PdfDocument, int, bool)? _turnShown;

  /// The two pages showing half-way through a half-page turn
  /// ([_Transitions._halves]) when [_turnShown] was last looked at.
  Set<(PdfDocument, int)> _halvesShown = const {};

  int get _pageCount => widget.document.pages.length;

  /// Pages in the score (for timed page turns).
  int get pageCount => _pageCount;
  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;

  /// The paged view's size, once laid out (for zooms kept as fractions).
  Size? _viewSize;

  /// The page and place on it ([_Zoom._tallPlace]) when the view was
  /// resized, until its zoom follows.
  ({int page, double? place})? _resizedFrom;

  /// The page's shape (width over height) its zoom was last set for.
  double? _zoomAspect;

  /// The zoom when a pinch or pan began.
  Matrix4? _zoomAtStart;
  bool get _canHold => _holdSet(ReaderGesture.hold);

  /// Builds this view again ([_Run._reanchor]).
  void _rebuild(VoidCallback change) => setState(change);

  /// The sheets are off centre: a swipe or a slide is under way.
  void _slideMoved() => setPageSliding(this, _slide.value != 0);

  @override
  void initState() {
    super.initState();
    _zoom.addListener(_boundWidthPan);
    _slide.addListener(_slideMoved);
    // Opened on a remembered page: start the scroll view there.
    _scrollPage = widget.page;
    if (widget.still) _dragTurnPage = widget.page;
    _syncTurn();
    _scheduleDrawAhead();
    if (widget.page > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreScrollPage());
    }
  }

  @override
  void didUpdateWidget(ScoreView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pieceRevision != widget.pieceRevision ||
        oldWidget.page != widget.page) {
      final now = _travelClock.elapsedMilliseconds;
      _rapid = now - _lastTurnMs < 500;
      _lastTurnMs = now;
      _travel = oldWidget.pieceRevision != widget.pieceRevision
          ? (widget.direction < 0 ? -1 : 1)
          : (widget.page - oldWidget.page).sign;
    }
    _scheduleDrawAhead();
    if (oldWidget.pieceRevision != widget.pieceRevision ||
        !identical(oldWidget.document, widget.document)) {
      _documentChanged();
      return _syncTurn();
    }
    if (oldWidget.page != widget.page ||
        oldWidget.twoUp != widget.twoUp ||
        oldWidget.layout.fit != widget.layout.fit ||
        oldWidget.layout.tallPage != widget.layout.tallPage ||
        oldWidget.layout.halfView != widget.layout.halfView ||
        oldWidget.scrollMode != widget.scrollMode ||
        (oldWidget.canvasZoom && !widget.canvasZoom) ||
        _reshaped) {
      // The same page stays where it was, as far down.
      final from =
          _resizedFrom ??
          (
            page: oldWidget.page,
            place: oldWidget.layout.tallPage ? _tallPlace(_zoomAspect) : null,
          );
      _applyZoom(place: from.page == widget.page ? from.place : null);
    }
    if (oldWidget.canvasZoom != widget.canvasZoom) _syncPan();
    _followHeights(oldWidget);
    if ((oldWidget.page != widget.page && widget.page != _dragTurnPage) ||
        oldWidget.twoUp != widget.twoUp ||
        oldWidget.layout.alternate != widget.layout.alternate ||
        oldWidget.layout.halfView != widget.layout.halfView ||
        oldWidget.layout.fit != widget.layout.fit ||
        oldWidget.scrollMode != widget.scrollMode ||
        (oldWidget.reflow == null) != (widget.reflow == null)) {
      cancelPageSlide();
    }
    if (widget.scrollMode && widget.page != _scrollPage && _scroll.hasClients) {
      _scrollPage = _scrollAsked = widget.page;
      _scrollTo(_pageTop(widget.page), jump: widget.jumped);
    }
    if (widget.scrollMode &&
        widget.reflow == null &&
        (!oldWidget.scrollMode || oldWidget.reflow != null)) {
      _scrollPage = widget.page;
      // Back to scrolling: the list counts from this score again.
      _runRestarted();
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreScrollPage());
    }
    if (!widget.scrollMode || widget.reflow != null) {
      _clearScrollTarget();
      _scrollSize = null;
    }
    if (_runPending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _readPending());
    }
    _syncTurn();
  }

  /// The reader moved on to another setlist piece: its pages carry on the
  /// strip. Arrived by a swipe ([ScoreView.still]), the page is already
  /// where the swipe left it, and a swipe still under the finger goes on;
  /// otherwise the page turns in. Its zoom, reflow and scroll position are
  /// its own.
  void _documentChanged() {
    _resizedFrom = null;
    // Scrolled on into this piece ([_Run]): the list already shows it
    // where it is, and goes on moving as it was.
    final into = _scrollingInto;
    if (into != null &&
        into == _source?.index &&
        _runAnchor != null &&
        _scroll.hasClients) {
      _scrollingInto = null;
      _awaitingPiece = false;
      _scrollPage = widget.page;
      return;
    }
    _runRestarted();
    _strip = GlobalKey<ReflowStripState>();
    _clearScrollTarget();
    _scrollSize = null;
    _scrollPage = widget.page;
    if (widget.still && _awaitingPiece) {
      _dragTurnPage = widget.page;
    } else {
      // The turns that waited for this piece play once it's built (below).
      cancelPageSlide(keepQueued: true);
    }
    _awaitingPiece = false;
    _pullMoved = true;
    _applyZoom();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _awaitingPiece) return;
      _restoreScrollPage(arrived: true);
      if (_queuedSwipeEnd case final velocity?) {
        _queuedSwipeEnd = null;
        _updateSwipeOffset();
        _swipeEnd(velocity);
      }
      // Only the turns that waited for this piece, each once: one that
      // starts a slide into yet another piece makes the next wait again
      // (it goes back on the list), and playing the list until it's empty
      // would then never end.
      final waiting = [..._queuedSteps];
      _queuedSteps.clear();
      for (final dir in waiting) {
        _step(dir);
      }
    });
  }

  void preparePieceChange({required bool keepSlide}) {
    // Scrolled into it: the list is already there, and keeps moving.
    if (_scrollingInto != null) return;
    _awaitingPiece = true;
    if (!keepSlide) cancelPageSlide();
  }

  /// Stops any slide and puts the sheets back in the middle. Turns waiting
  /// for a piece to arrive go too, unless [keepQueued]: else one could
  /// fire on some later piece change.
  void cancelPageSlide({bool keepQueued = false}) {
    _pendingSlide = null;
    _settleRevision++;
    _dragTurnPage = null;
    _settle.stop();
    _slide.value = 0;
    _swipeAxis = 0;
    _drag = Offset.zero;
    _queuedSwipeEnd = null;
    if (!keepQueued) _queuedSteps.clear();
  }

  @override
  void dispose() {
    PageRenders.shared.clearWindow(this);
    _zoom.dispose();
    _turnCurve.dispose();
    _turn.dispose();
    _settle.dispose();
    _coast.dispose();
    _tallStep.dispose();
    _panTick.dispose();
    _sharp.dispose();
    _fitSharpness.dispose();
    _slide.removeListener(_slideMoved);
    setPageSliding(this, false);
    _slide.dispose();
    _scroll.dispose();
    _ring.dispose();
    _unlock.dispose();
    _twoTap?.cancel();
    _multiHold?.cancel();
    super.dispose();
  }

  /// Next/previous step: a page in paged mode; in scroll mode the next
  /// page top (or split line) if it's on screen, else most of a screen.
  void step(int dir) => _step(dir);

  /// Automatic scrolling: moves the pages up by [fraction] of the screen,
  /// and with [onward] on into the setlist's next piece, as through a
  /// page. False once the end (or going back, the top) is reached, or
  /// when not in scroll mode.
  bool scrollBy(double fraction, {bool onward = false}) =>
      _scrollBy(fraction, onward: onward);

  /// Top of this page ([dir] -1) or bottom (1); stepped auto-scroll.
  void pageEdge(int dir) => _pageEdge(dir);
  double? scrollMove(double fraction, {bool onward = false}) =>
      _scrollMove(fraction, onward: onward);

  /// A drag, or the fling after it, is moving the pages.
  bool get dragged => _scrollHeld && _scrollTarget == null;

  /// The pages scroll with the music, not to a page they were sent to.
  bool get movesOn => _movingOn || dragged;

  /// The list is moving by itself or under a finger.
  bool get scrolling => _scrollHeld;

  /// A turn on still has some of this page to show: a tall page not yet
  /// at its bottom.
  bool get moreOnPage {
    final tall = _tallExtent();
    return tall != null && tall.offset < tall.max - 1;
  }

  /// Reflow's timed turn: half a screen on. False at the end.
  bool turnReflow() => _strip.currentState?.step(1) ?? false;

  /// The paged view's zoom (page markers keep their size on screen by it).
  ValueListenable<Matrix4> get zoom => _zoom;

  /// After a jump to [page]: brings the point [fy] of the way down it near
  /// the top of the screen, once the page shows. Scrolling pages scroll
  /// there (straight there with [jump]) and a tall page moves down to it;
  /// other views show the whole page already.
  void showPoint(int page, double fy, {bool jump = false}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showPoint(page, fy, jump: jump);
      });

  /// Scrolled part-way down [page] (or along it, in Reflow): back to its
  /// start. Nothing to do in the views that show it whole.
  void showTop(int page) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _showTop(page);
  });

  /// Music never flips: in a right-to-left app (Arabic, Hebrew) the score
  /// still reads left to right. The two-up Row, the page animations and
  /// everything drawn on a page stay left-to-right, and tap zones and
  /// swipes go by the physical side of the screen (see [hitZone]).
  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.ltr, child: _gestures());
  }
}

/// Starts the list on the open page, so its first frame isn't another's.
class _PageScrollController extends ScrollController {
  _PageScrollController(this._start) {
    addListener(_trackDirection);
  }

  double? _previous;
  bool forward = true;

  void _trackDirection() {
    if (positions.length != 1) return;
    final now = offset;
    final before = _previous;
    if (before != null && now != before) forward = now > before;
    _previous = now;
  }

  @override
  void attach(ScrollPosition position) {
    super.attach(position);
    _previous = position.hasPixels ? position.pixels : null;
    forward = true;
  }

  final double Function() _start;

  @override
  double get initialScrollOffset => _start();
}
