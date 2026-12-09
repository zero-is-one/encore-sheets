import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/page_renders.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/pdf/page_sharpness.dart';
import '../../../core/theme/encore_colors.dart';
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
import 'scroll_pages.dart';
import 'spread_row.dart';
import 'tap_burst.dart';
import 'tap_zones.dart';
import 'unlock_ring.dart';

part 'score_view_ahead.dart';
part 'score_view_drag.dart';
part 'score_view_fingers.dart';
part 'score_view_layouts.dart';
part 'score_view_pan.dart';
part 'score_view_pieces.dart';
part 'score_view_scroll.dart';
part 'score_view_steps.dart';
part 'score_view_swipe.dart';
part 'score_view_taps.dart';
part 'score_view_wheel.dart';
part 'score_view_zoom.dart';

/// Shows the score and turns gestures into reader actions:
/// - tap a zone of the page (left edge, centre, right edge: see
///   [ReaderPrefs]) for its action, by default previous / show or hide
///   controls / next; with corner shortcuts on and the controls hidden,
///   the top corners run their shortcut ([onCorner])
/// - swipe to turn the page
/// - pinch to zoom
/// - tap and hold anywhere for the display options ([onHold])
/// - tap with two fingers at once ([onTwoFingerTap]); on a zoomed
///   page two quick two-finger taps put the zoom back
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
    required this.onAnnotate,
    this.onHold,
    this.onTwoFingerTap,
    this.performing = false,
    this.controlsHidden,
    this.pageOverlay,
    this.onCorner,
    this.onUnlock,
    this.onLockedTaps,
    this.reflow,
    this.reflowZoom = 1.5,
    this.reflowScroll = false,
    this.onReflowZoom,
    this.onReflowSpeed,
    this.onReflowPlayPause,
    this.pageCrop,
    this.linesOf,
    this.geometryRevision,
    this.onStylusMarkup,
    this.pieceRevision,
    this.previousPiece,
    this.nextPiece,
    this.onSwipedPast,
    this.still = false,
    this.annotating = false,
    this.canvasZoom = false,
    this.layout = const ScoreLayout(),
    this.pageZoom,
    this.onZoomed,
    super.key,
  });

  /// The setlist pieces before and after this score. Swiping past the
  /// first or last page pulls them in beside it, as more pages of the same
  /// score, and letting go there calls [onSwipedPast] with the direction.
  final int? pieceRevision;
  final ScoreNeighbour? previousPiece;
  final ScoreNeighbour? nextPiece;
  final ValueChanged<int>? onSwipedPast;

  /// Arrived by a swipe from the neighbouring piece: the page is already in
  /// place, so it shows without a turn animation.
  final bool still;

  /// Annotating on the page (with nothing open over it): only a very fast
  /// sideways swipe turns ([fastSwipeTurn]), as in scroll mode.
  final bool annotating;

  /// In annotate mode the page is a canvas: two fingers (or Ctrl and the
  /// wheel) zoom it well below its fit and pan it anywhere, and nothing is
  /// remembered. When it ends, the page goes back to the zoom it had.
  final bool canvasZoom;

  /// Fit, half-page and alternate turns.
  final ScoreLayout layout;

  /// Each page's remembered zoom (single pages only), and a call when the
  /// zoom of [page] changes (null: back to the fit).
  final PageZoom? Function(int page)? pageZoom;
  final void Function(int page, PageZoom? zoom)? onZoomed;

  /// Markup was started by the stylus touching the page.
  final VoidCallback? onStylusMarkup;

  /// Each page's crop and straightening (0-based page), if any.
  final ({Rect? rect, double angle}) Function(int page)? pageCrop;

  /// Each page's lines of music (page fractions), for Line by line turns;
  /// null while not known ([_Steps]).
  final List<Rect>? Function(int page)? linesOf;

  /// Changes when page measurements or crop geometry change.
  final Object? geometryRevision;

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
  final VoidCallback onAnnotate;

  /// The page was touched and held ([ReaderPrefs.holdForDisplay]).
  final VoidCallback? onHold;

  /// A tap with two fingers at once, while reading
  /// or annotating. Not while performing, where a two-finger tap counts
  /// toward [onLockedTaps].
  final VoidCallback? onTwoFingerTap;
  final bool performing;

  /// The reader's controls are hidden (corner shortcuts only act then).
  /// Asked at each tap, since showing or hiding the controls doesn't build
  /// this view again.
  final ValueGetter<bool>? controlsHidden;

  /// Drawn over each page (0-based index), inside its bounds.
  final Widget Function(int page)? pageOverlay;
  final ValueChanged<CornerAction>? onCorner;
  final VoidCallback? onUnlock;

  /// Several quick taps on the centre while [performing].
  final VoidCallback? onLockedTaps;

  /// Reflow: these regions (page and page fractions) end to end in one
  /// horizontal line ([ReflowStrip]); null shows whole pages. [scrollMode]
  /// should be on with it.
  final List<ReflowZone>? reflow;

  /// Reflow's zoom (1–3), and a call when a pinch changes it.
  final double reflowZoom;
  final ValueChanged<double>? onReflowZoom;

  /// Reflow scrolls by itself: turns change the speed ([onReflowSpeed],
  /// 1 faster, -1 slower) and a centre tap pauses or resumes
  /// ([onReflowPlayPause]). Otherwise turns move half a screen.
  final bool reflowScroll;
  final ValueChanged<int>? onReflowSpeed;
  final VoidCallback? onReflowPlayPause;

  @override
  State<ScoreView> createState() => ScoreViewState();
}

class ScoreViewState extends State<ScoreView> with TickerProviderStateMixin {
  final _zoom = TransformationController();
  final _scroll = ScrollController();
  var _strip = GlobalKey<ReflowStripState>();
  final _ring = HoldRingController();
  final _unlock = UnlockRingController();
  final _burst = TapBurst();
  final _fingerTaps = FingerTaps();

  /// A two-finger tap on a zoomed page, waiting to see if a second one
  /// follows ([_MultiTaps]).
  Timer? _twoTap;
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
  int _scrollRevision = 0;
  bool _drawAheadScheduled = false;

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

  /// How sharp the page showing is drawn ([PageSharpness]), and the fixed
  /// 1 the pages beside it are drawn at.
  final _sharp = ValueNotifier<double>(1);
  final _fitSharpness = ValueNotifier<double>(1);

  /// The running slide's destination. A null page is a setlist boundary.
  ({int dir, int? page})? _pendingSlide;
  int _settleRevision = 0;

  bool _awaitingPiece = false;
  final _queuedSteps = <int>[];
  double? _queuedSwipeEnd;

  /// The page a swipe just turned to (shown without a turn animation).
  int? _dragTurnPage;

  int get _pageCount => widget.document.pages.length;

  /// Pages in the score (for timed page turns).
  int get pageCount => _pageCount;
  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;

  /// The paged view's size, once laid out (for zooms kept as fractions).
  Size? _viewSize;

  /// The zoom when a pinch or pan began.
  Matrix4? _zoomAtStart;
  bool get _canHold =>
      widget.enabled && widget.prefs.holdForDisplay && !widget.performing;

  /// The sheets are off centre: a swipe or a slide is under way.
  void _slideMoved() => setPageSliding(this, _slide.value != 0);

  @override
  void initState() {
    super.initState();
    _slide.addListener(_slideMoved);
    // Opened on a remembered page: start the scroll view there.
    _scrollPage = widget.page;
    if (widget.still) _dragTurnPage = widget.page;
    _scheduleDrawAhead();
    if (widget.page > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreScrollPage());
    }
  }

  @override
  void didUpdateWidget(ScoreView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleDrawAhead();
    if (oldWidget.pieceRevision != widget.pieceRevision ||
        !identical(oldWidget.document, widget.document)) {
      return _documentChanged();
    }
    if (oldWidget.page != widget.page ||
        oldWidget.twoUp != widget.twoUp ||
        oldWidget.layout.fit != widget.layout.fit ||
        oldWidget.layout.tallPage != widget.layout.tallPage ||
        oldWidget.layout.halfView != widget.layout.halfView ||
        oldWidget.scrollMode != widget.scrollMode ||
        (oldWidget.canvasZoom && !widget.canvasZoom)) {
      _applyZoom();
    }
    if (oldWidget.canvasZoom != widget.canvasZoom) _syncPan();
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
      _scrollPage = widget.page;
      _scrollTo(_pageTop(widget.page));
    }
    if (widget.scrollMode &&
        widget.reflow == null &&
        (!oldWidget.scrollMode || oldWidget.reflow != null)) {
      _scrollPage = widget.page;
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreScrollPage());
    }
    if (!widget.scrollMode || widget.reflow != null) {
      _clearScrollTarget();
      _scrollSize = null;
    }
  }

  /// The reader moved on to another setlist piece: its pages carry on the
  /// strip. Arrived by a swipe ([ScoreView.still]), the page is already
  /// where the swipe left it, and a swipe still under the finger goes on;
  /// otherwise the page turns in. Its zoom, reflow and scroll position are
  /// its own.
  void _documentChanged() {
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
    _applyZoom();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _awaitingPiece) return;
      _restoreScrollPage();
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
    super.dispose();
  }

  /// Next/previous step: a page in paged mode; in scroll mode the next
  /// page top (or split line) if it's on screen, else most of a screen.
  void step(int dir) => _step(dir);

  /// Automatic scrolling: moves the pages up by [fraction] of the screen.
  /// False once the end is reached (or when not in scroll mode).
  bool scrollBy(double fraction) => _scrollBy(fraction);

  /// Top of this page ([dir] -1) or bottom (1); stepped auto-scroll.
  void pageEdge(int dir) => _pageEdge(dir);
  double? scrollMove(double fraction) => _scrollMove(fraction);

  /// Reflow's timed turn: half a screen on. False at the end.
  bool turnReflow() => _strip.currentState?.step(1) ?? false;

  /// The paged view's zoom (page markers keep their size on screen by it).
  ValueListenable<Matrix4> get zoom => _zoom;

  /// After a jump to [page]: brings the point [fy] of the way down it near
  /// the top of the screen, once the page shows. Scrolling pages scroll
  /// there and a tall page moves down to it; other views show the whole
  /// page already.
  void showPoint(int page, double fy) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showPoint(page, fy);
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
