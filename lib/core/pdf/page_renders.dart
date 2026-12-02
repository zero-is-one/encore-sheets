import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

/// One drawing of a page: which document and page (1-based) and its width
/// in pixels. The paper's tone isn't part of it: it's applied as the page
/// is painted ([CachedPageView]), so a drawing serves every tone.
typedef PageRenderKey = ({PdfDocument document, int page, int width});

/// Finished page drawings, shared by every page on screen, so turning or
/// sliding to a page shows an image already drawn rather than drawing the
/// PDF then.
///
/// - Pages on screen ask for their drawing ([take]) and get it at once if
///   it's there; otherwise the nearest size of it stands in while it draws.
///   Their drawings go to pdfrx straight away at high priority, ahead of
///   anything drawn ahead, and a drawing ahead that's running is stopped
///   to make way (it's asked for again after).
/// - The reader names the pages around the one showing ([setWindow]),
///   nearest first: they're drawn ahead one at a time at low priority,
///   kept from eviction, and work for pages no longer near is dropped or
///   cancelled. At most [_maxAhead] wait.
/// - Drawings use at most [budgetBytes]; the least recently used go first.
///   When the system runs short of memory, or a drawing fails for want of
///   it, everything outside the window goes and the window narrows a step
///   ([ahead], [behind]).
///
/// pdfrx draws every page on one background isolate, so drawing more than
/// one page at once wouldn't be faster: what matters is that a page the
/// player is waiting for is never queued behind one they aren't.
class PageRenders with WidgetsBindingObserver {
  PageRenders._() {
    WidgetsBinding.instance.addObserver(this);
  }

  static final shared = PageRenders._();

  /// Pages kept drawn ahead of and behind the one showing, by how short
  /// of memory the app has been.
  static const _windows = [(ahead: 5, behind: 3), (ahead: 4, behind: 2)];
  static const _smallest = (ahead: 2, behind: 1);
  int _squeeze = 0;
  int get ahead => _window.ahead;
  int get behind => _window.behind;
  ({int ahead, int behind}) get _window =>
      _squeeze < _windows.length ? _windows[_squeeze] : _smallest;

  /// Background drawings waiting at once; further ones are dropped.
  static const _maxAhead = 10;

  int budgetBytes = 256 << 20;
  int _bytes = 0;

  /// Oldest first (map literals keep insertion order).
  final _images = <PageRenderKey, ui.Image>{};

  /// Pages the reader wants kept (document → 1-based pages).
  var _near = <PdfDocument, Set<int>>{};

  /// Drawings ahead, nearest first, waiting their turn.
  final _ahead = <PageRenderKey>[];

  /// Drawings asked of pdfrx and not back yet: those for pages on screen,
  /// and at most one ahead.
  final _running =
      <PageRenderKey, ({PdfPageRenderCancellationToken token, bool ahead})>{};

  /// Ticks when a drawing is added ([lastAdded]), for pages to look again.
  final changes = ValueNotifier<int>(0);

  /// The drawing [changes] last ticked for.
  PageRenderKey? lastAdded;

  /// The page box last laid out in the reader, in pixels: the size drawn
  /// ahead at.
  Size? readerBox;

  /// The width, in pixels, [page] is drawn at to fill [box] (pixels)
  /// without changing shape, in steps of 16 so near sizes share a drawing;
  /// at most 300 dpi.
  static int widthFor(PdfPage page, Size box) {
    final scale = math.min(
      300 / 72,
      math.min(box.width / page.width, box.height / page.height),
    );
    return math.max(16, (page.width * scale / 16).round() * 16);
  }

  /// [key]'s drawing, if there is one: a handle the caller disposes. If
  /// not, the largest other size of the page stands in (null if none) and
  /// [key] is drawn now.
  ({ui.Image image, bool exact})? take(PageRenderKey key) {
    final exact = _images.remove(key);
    if (exact != null) {
      _images[key] = exact; // most recently used
      return (image: exact.clone(), exact: true);
    }
    _want(key);
    ui.Image? best;
    for (final e in _images.entries) {
      final k = e.key;
      if (k.document == key.document &&
          k.page == key.page &&
          (best == null || e.value.width > best.width)) {
        best = e.value;
      }
    }
    return best == null ? null : (image: best.clone(), exact: false);
  }

  /// The pages around the one showing, nearest first: drawn ahead and
  /// kept. Replaces the last window.
  void setWindow(List<PageRenderKey> pages) {
    final near = <PdfDocument, Set<int>>{};
    for (final k in pages) {
      (near[k.document] ??= {}).add(k.page);
    }
    _near = near;
    _ahead
      ..clear()
      ..addAll(
        pages
            .where((k) => !_images.containsKey(k) && !_running.containsKey(k))
            .take(_maxAhead),
      );
    for (final MapEntry(:key, :value) in _running.entries) {
      if (value.ahead && !_isNear(key)) value.token.cancel();
    }
    _trim();
    _pumpAhead();
  }

  /// A page asking for [key] has gone (or changed size): stop drawing it,
  /// unless it's near the page showing and will be wanted again soon.
  void release(PageRenderKey key) {
    final r = _running[key];
    if (r != null && !r.ahead && !_isNear(key)) r.token.cancel();
  }

  bool _isNear(PageRenderKey k) => _near[k.document]?.contains(k.page) ?? false;

  /// A page on screen needs [key]: draw it now, before anything ahead.
  void _want(PageRenderKey key) {
    if (_running.containsKey(key)) return;
    _ahead.remove(key);
    // A drawing ahead would hold this one up: stop it ([_finish] puts it
    // back in line).
    for (final r in _running.values) {
      if (r.ahead) r.token.cancel();
    }
    unawaited(_run(key, ahead: false));
  }

  /// Starts the nearest drawing ahead, if nothing is being drawn.
  void _pumpAhead() {
    while (_running.isEmpty && _ahead.isNotEmpty) {
      final key = _ahead.removeAt(0);
      if (_images.containsKey(key)) continue;
      unawaited(_run(key, ahead: true));
    }
  }

  Future<void> _run(PageRenderKey key, {required bool ahead}) async {
    final PdfPage page;
    final PdfPageRenderCancellationToken token;
    try {
      page = key.document.pages[key.page - 1];
      token = page.createCancellationToken();
    } catch (_) {
      return _pumpAhead(); // the document has closed
    }
    _running[key] = (token: token, ahead: ahead);
    ui.Image? image;
    try {
      image = await page.renderForDisplay(
        fullWidth: key.width.toDouble(),
        fullHeight: key.width * page.height / page.width,
        cancellationToken: token,
        priority: ahead
            ? PdfPageRenderPriority.low
            : PdfPageRenderPriority.high,
      );
    } on PdfException catch (e) {
      debugPrint('Page ${key.page} not drawn: $e');
    } catch (e) {
      // Most likely out of memory for the pixels: make room, try smaller.
      debugPrint('Page ${key.page} not drawn: $e');
      didHaveMemoryPressure();
    }
    _running.remove(key);
    if (image != null && !token.isCanceled) {
      _add(key, image);
    } else {
      image?.dispose();
      // Stopped to let a page on screen go first: back to the front of
      // the line, if it's still near.
      if (ahead && token.isCanceled && _isNear(key) && !_ahead.contains(key)) {
        _ahead.insert(0, key);
      }
    }
    _pumpAhead();
  }

  void _add(PageRenderKey key, ui.Image image) {
    final old = _images.remove(key);
    if (old != null) _drop(old);
    _images[key] = image;
    _bytes += _sizeOf(image);
    _trim();
    lastAdded = key;
    changes.value++;
  }

  static int _sizeOf(ui.Image image) => image.width * image.height * 4;

  void _drop(ui.Image image) {
    _bytes -= _sizeOf(image);
    image.dispose();
  }

  /// Least recently used first, until under budget; the window stays.
  void _trim({bool all = false}) {
    if (!all && _bytes <= budgetBytes) return;
    for (final k in _images.keys.toList()) {
      if (!all && _bytes <= budgetBytes) break;
      if (_isNear(k)) continue;
      _drop(_images.remove(k)!);
    }
  }

  /// Short of memory: let go of everything outside the window, and keep
  /// fewer pages drawn ahead from now on.
  @override
  void didHaveMemoryPressure() {
    _squeeze = math.min(_squeeze + 1, _windows.length);
    budgetBytes = math.max(32 << 20, budgetBytes * 3 ~/ 4);
    _trim(all: true);
  }

  @visibleForTesting
  int get cachedCount => _images.length;
}
