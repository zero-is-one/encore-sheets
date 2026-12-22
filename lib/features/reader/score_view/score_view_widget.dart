part of 'score_view.dart';

/// Shows the score and turns gestures into reader actions:
/// - tap a zone of the page (left edge, centre, right edge: see
///   [ReaderPrefs]) for its action, by default previous / show or hide
///   controls / next; with corner shortcuts on and the controls hidden,
///   the top corners run their shortcut ([onCorner])
/// - swipe to turn the page
/// - pinch to zoom
/// - tap with two or three fingers at once, or hold one, two or three
///   still, for the action set for it ([onGesture]); on a zoomed page two
///   quick two-finger taps put the zoom back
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
    this.onStepped,
    required this.onToggleControls,
    required this.onAnnotate,
    this.onGesture,
    this.performing = false,
    this.controlsHidden,
    this.pageOverlay,
    this.onCorner,
    this.onUnlock,
    this.onLockedTaps,
    this.reflow,
    this.reflowFinding = false,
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
    this.renderNeighbours,
    this.slidePiece,
    this.canCross,
    this.alternateOffset = false,
    this.leadsSpread = false,
    this.previousPiece,
    this.nextPiece,
    this.onSwipedPast,
    this.scrollRun,
    this.still = false,
    this.jumped = false,
    this.fromEnd = false,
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
  final List<ScoreNeighbour> Function(int direction, int pages)?
  renderNeighbours;
  final ScoreNeighbour? Function(int)? slidePiece;
  final bool Function(int)? canCross;
  final bool alternateOffset;

  /// Another device shows the facing page (Ensemble spread): turns go two
  /// pages at a time, here too with one page showing.
  final bool leadsSpread;
  final ScoreNeighbour? previousPiece;
  final ScoreNeighbour? nextPiece;
  final ValueChanged<int>? onSwipedPast;

  /// Scroll view in a setlist: the pieces around this one, scrolled
  /// through as more pages of one long score ([ScoreRun]).
  final ScoreRun? scrollRun;

  /// Arrived by a swipe from the neighbouring piece: the page is already in
  /// place, so it shows without a turn animation.
  final bool still;

  /// [page] was jumped to (the seek bar, a bookmark, a link...), not turned
  /// to: scrolling pages go straight there instead of running past
  /// everything in between.
  final bool jumped;

  /// Arrived turning back from the next piece: the scrolling pages start
  /// at the end of the last one, where the music left off.
  final bool fromEnd;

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

  /// A turn that didn't go through [onTurn]: down a tall page or along the
  /// scrolling pages. Automatic scrolling's own moves don't count.
  final VoidCallback? onStepped;
  final VoidCallback onToggleControls;
  final VoidCallback onAnnotate;

  /// A tap with several fingers at once, or a hold
  /// ([ReaderPrefs.gestures]), while reading; taps also while annotating.
  /// Not while performing, where a tap with several fingers counts toward
  /// [onLockedTaps] and a two-finger hold unlocks.
  final ValueChanged<ReaderGesture>? onGesture;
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

  /// Reflow is still finding systems: more music is on its way, so the
  /// strip holds at its end instead of turning past it.
  final bool reflowFinding;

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
