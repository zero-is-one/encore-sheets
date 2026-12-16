import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'render_budget.dart';

/// One drawing of a page: which document and page (1-based) and its width
/// in pixels. The paper's tone isn't part of it: it's applied as the page
/// is painted ([CachedPageView]), so a drawing serves every tone.
typedef PageRenderKey = ({PdfDocument document, int page, int width});

enum PageRenderDemand { visible, incoming, refinement, nearby }

typedef PageRenderCallback = void Function(
  ui.Image image,
  PageRenderKey actual,
);

/// Finished page drawings, shared by every page on screen, so turning or
/// sliding to a page shows an image already drawn rather than drawing the
/// PDF then.
///
/// - Pages on screen ask for their drawing ([take]) and get it at once if
///   it's there; otherwise the nearest size of it stands in while it draws.
///   Visible sheets go first, then the incoming sheet, then speculation.
///   Useful work already drawing can finish.
/// - The reader names the pages around the one showing ([setWindow]),
///   nearest first: they're drawn ahead one at a time at low priority,
///   preferred during eviction, and work for pages no longer near is dropped or
///   cancelled. At most [_maxAhead] wait.
/// - Drawings use at most [budgetBytes]; the least recently used go first.
///   The budget counts the drawings on screen too: a page holding a
///   drawing ([PageRenderWatch]) keeps its pixels alive even once the
///   cache lets go of it, so dropping it would free nothing. When the
///   system runs short of memory, or a drawing fails for want of it,
///   everything outside the window goes and the window narrows a step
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
  final _clock = Stopwatch()..start();
  late RenderBudget _budget = RenderBudget(_pixels);
  static int get _pixels {
    final size =
        WidgetsBinding.instance.platformDispatcher.views.first.physicalSize;
    return (size.width * size.height).round();
  }

  Future<void> configure() async {
    final memory = await RenderBudget.androidMemory();
    if (_budget.squeeze == 0) {
      _budget = RenderBudget(_pixels, memoryMiB: memory);
    }
  }

  int get _squeeze => _budget.squeeze;
  int get ahead => _window.ahead;
  int get behind => _window.behind;
  ({int ahead, int behind}) get _window =>
      _squeeze < _windows.length ? _windows[_squeeze] : _smallest;

  /// Background drawings waiting at once; further ones are dropped.
  static const _maxAhead = 10;

  /// Cached drawings and those held on screen together. About a two-up
  /// spread's window at tablet sharpness; the window gives way before it.
  int get budgetBytes => _budget.bytes;
  final _attempts = <PageRenderKey, int>{};
  final _failures = <PageRenderKey, Map<PageRenderCallback, VoidCallback>>{};

  /// Bytes of the drawings in the cache.
  int _bytes = 0;

  /// Oldest first (map literals keep insertion order).
  final _images = <PageRenderKey, ui.Image>{};

  /// Handles given out ([take], [watch]) and not yet given back, by the
  /// drawing they share, with its size. Clones share one drawing's pixels.
  final _held = <PageRenderKey, ({int count, int bytes})>{};

  /// Bytes of drawings held on screen that the cache no longer has.
  int get _heldElsewhere {
    var bytes = 0;
    for (final MapEntry(:key, :value) in _held.entries) {
      if (!_images.containsKey(key)) bytes += value.bytes;
    }
    return bytes;
  }

  /// Everything the drawings take: the cache and what's held besides.
  int get _usedBytes => _bytes + _heldElsewhere;

  ui.Image _handOut(PageRenderKey key, ui.Image image) {
    final held = _held[key];
    _held[key] = (count: (held?.count ?? 0) + 1, bytes: _sizeOf(image));
    return image.clone();
  }

  /// A handle from [take] or [watch] for [key]'s drawing was disposed.
  void giveBack(PageRenderKey key) {
    final held = _held[key];
    if (held == null) return;
    if (held.count <= 1) {
      _held.remove(key);
    } else {
      _held[key] = (count: held.count - 1, bytes: held.bytes);
    }
  }

  /// Each reader's plan, recalculated when the memory window changes.
  final _windowsByReader =
      <Object, List<PageRenderKey> Function(int ahead, int behind)>{};
  var _near = <PageRenderKey>{};
  final _consumers =
      <PageRenderKey, Map<PageRenderCallback, PageRenderDemand>>{};
  final _pending = <PageRenderKey>{};
  bool _pumpScheduled = false;

  /// Drawings ahead, nearest first, waiting their turn.
  final _ahead = <PageRenderKey>[];

  /// One render in flight keeps the queue responsive to changes in demand.
  ({PageRenderKey key, PdfPageRenderCancellationToken token})? _running;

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

  /// Use the smallest cached drawing with enough pixels. A smaller
  /// drawing can stand in while the requested size renders. The handle is
  /// the caller's: [giveBack] its [key] once it's disposed.
  ({ui.Image image, bool sufficient, PageRenderKey key})? take(
    PageRenderKey key,
  ) {
    PageRenderKey? best = _images.containsKey(key) ? key : null;
    if (best == null) {
      for (final candidate in _images.keys) {
        if (candidate.document != key.document || candidate.page != key.page) {
          continue;
        }
        final previous = best;
        if (previous == null ||
            (previous.width < key.width && candidate.width > previous.width) ||
            (candidate.width >= key.width &&
                candidate.width < previous.width)) {
          best = candidate;
        }
      }
    }
    if (best == null) return null;
    final image = _images.remove(best)!;
    _images[best] = image;
    return (
      image: _handOut(best, image),
      sufficient: best.width >= key.width,
      key: best,
    );
  }

  bool _hasEnoughPixels(PageRenderKey key) =>
      _images.containsKey(key) ||
      _images.keys.any(
        (other) =>
            other.document == key.document &&
            other.page == key.page &&
            other.width >= key.width,
      );

  /// Subscribe to the completed render. The consumer owns its image (and
  /// gives the supplied actual key back when it disposes it) and can change the request's
  /// priority without restarting it.
  ({VoidCallback release, ValueChanged<PageRenderDemand> prioritize}) watch(
    PageRenderKey key,
    PageRenderDemand demand,
    PageRenderCallback onImage, {
    bool hasPreview = false,
    required VoidCallback onFailure,
  }) {
    final consumers = _consumers[key] ??= {};
    (_failures[key] ??= {})[onImage] = onFailure;
    void updateDemand(PageRenderDemand priority) {
      consumers[onImage] = hasPreview && priority == PageRenderDemand.visible
          ? PageRenderDemand.refinement
          : priority;
      final job = _running;
      if (hasPreview ||
          priority.index > PageRenderDemand.incoming.index ||
          job == null ||
          (job.key.document == key.document &&
              job.key.page == key.page &&
              RenderBudget.retryWidth(job.key.width, _attempts[job.key] ?? 0) >=
                  key.width) ||
          !_pending.contains(key)) {
        return;
      }
      if (!(_consumers[job.key]?.values.any((d) => d.index <= priority.index) ??
          false)) {
        job.token.cancel();
      }
    }

    final job = _running;
    if (!_images.containsKey(key) &&
        (job == null || job.key != key || job.token.isCanceled)) {
      _pending.add(key);
      _schedulePump();
    }
    updateDemand(demand);
    return (
      release: () {
        _failures[key]?.remove(onImage);
        consumers.remove(onImage);
        if (consumers.isNotEmpty || !identical(_consumers[key], consumers)) {
          return;
        }
        _consumers.remove(key);
        _failures.remove(key);
        _attempts.remove(key);
        _pending.remove(key);
        _cancelObsolete();
      },
      prioritize: (demand) {
        if (consumers.containsKey(onImage)) updateDemand(demand);
      },
    );
  }

  void setWindow(
    Object reader,
    List<PageRenderKey> Function(int ahead, int behind) plan,
  ) {
    _budget.recover(_clock.elapsed);
    _windowsByReader[reader] = plan;
    _refreshWindow();
  }

  /// Pages kept drawn for a reader tab that isn't showing, by tab.
  final _kept = <Object, List<PageRenderKey>>{};

  /// Keeps the drawings now on screen of [document]'s [pages] (1-based)
  /// for [holder], after every reader's window, until [letGo].
  void keep(Object holder, PdfDocument document, Set<int> pages) {
    _kept[holder] = [
      for (final key in _held.keys)
        if (key.document == document && pages.contains(key.page)) key,
    ];
    _refreshWindow();
  }

  void letGo(Object holder) {
    if (_kept.remove(holder) != null) _refreshWindow();
  }

  void clearWindow(Object reader) {
    if (_windowsByReader.remove(reader) != null) _refreshWindow();
  }

  void _refreshWindow() {
    _near = {
      for (final plan in _windowsByReader.values) ...plan(ahead, behind),
      for (final keys in _kept.values) ...keys,
    };
    _ahead
      ..clear()
      ..addAll(
        _near
            .where((k) => !_hasEnoughPixels(k) && _running?.key != k)
            .take(_maxAhead),
      );
    _cancelObsolete();
    _trim();
    _schedulePump();
  }

  void _cancelObsolete() {
    if (_running case final job?
        when !_near.contains(job.key) && !_consumers.containsKey(job.key)) {
      job.token.cancel();
    }
  }

  // Collect the spreads' requests from this frame before picking a job.
  void _schedulePump() {
    if (_pumpScheduled || _running != null) return;
    _pumpScheduled = true;
    scheduleMicrotask(() {
      _pumpScheduled = false;
      _pump();
    });
  }

  void _pump() {
    PageRenderKey? next;
    var rank = PageRenderDemand.nearby;
    _pending.removeWhere(_images.containsKey);
    for (final key in _pending) {
      for (final demand in _consumers[key]!.values) {
        if (next == null || demand.index < rank.index) {
          next = key;
          rank = demand;
        }
      }
      if (rank == PageRenderDemand.visible) break;
    }
    _ahead.removeWhere(_hasEnoughPixels);
    next ??= _ahead.firstOrNull;
    if (next == null) return;
    _pending.remove(next);
    _ahead.remove(next);
    unawaited(_run(next, rank));
  }

  Future<void> _run(PageRenderKey key, PageRenderDemand rank) async {
    final PdfPage page;
    final PdfPageRenderCancellationToken token;
    try {
      page = key.document.pages[key.page - 1];
      token = page.createCancellationToken();
    } catch (_) {
      _failed(key, retry: false);
      return _schedulePump();
    }
    final width = RenderBudget.retryWidth(key.width, _attempts[key] ?? 0);
    final reserve = RenderBudget.reservation(width, page.height / page.width);
    final speculative = !_consumers.containsKey(key);
    _trim(reserve: reserve, protectThrough: speculative ? key : null);
    if (speculative && _usedBytes + reserve > budgetBytes) {
      return _schedulePump();
    }
    _running = (key: key, token: token);
    ui.Image? image;
    try {
      image = await page.renderForDisplay(
        fullWidth: width.toDouble(),
        fullHeight: width * page.height / page.width,
        cancellationToken: token,
        priority: rank == PageRenderDemand.nearby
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
    _running = null;
    if (image != null && !token.isCanceled) {
      _attempts.remove(key);
      _add(key, image);
    } else {
      image?.dispose();
      // Stopped to let a page on screen go first: back to the front of
      // the line, if it's still near.
      if (!token.isCanceled) {
        _failed(key);
      } else {
        if (_consumers.containsKey(key)) {
          _pending.add(key);
        } else if (_near.contains(key) && !_ahead.contains(key)) {
          _ahead.insert(0, key);
        }
      }
    }
    _schedulePump();
  }

  void _failed(PageRenderKey key, {bool retry = true}) {
    if (!_consumers.containsKey(key)) return;
    final attempt = _attempts[key] ?? 0;
    if (retry && attempt < 2) {
      _attempts[key] = attempt + 1;
      _pending.add(key);
      return;
    }
    _attempts.remove(key);
    for (final notify
        in _failures[key]?.values.toList() ?? const <VoidCallback>[]) {
      scheduleMicrotask(notify);
    }
  }

  void _add(PageRenderKey key, ui.Image image) {
    // A fallback must never masquerade as a full-resolution cache entry.
    final actual = (
      document: key.document,
      page: key.page,
      width: math.min(key.width, image.width),
    );
    final cached = _images.putIfAbsent(actual, () {
      _bytes += _sizeOf(image);
      return image;
    });
    if (!identical(cached, image)) image.dispose();
    // A large drawing also satisfies smaller queued requests. Deliver the
    // actual key so every clone is returned against the right allocation.
    final satisfied = _pending
        .where(
          (k) =>
              k.document == actual.document &&
              k.page == actual.page &&
              k.width <= actual.width,
        )
        .toList();
    _pending.removeAll(satisfied);
    for (final request in {key, ...satisfied}) {
      _attempts.remove(request);
      final listeners = _consumers[request];
      if (listeners == null) continue;
      for (final consumer in listeners.keys.toList()) {
        consumer(_handOut(actual, cached), actual);
      }
    }
    _trim();
  }

  static int _sizeOf(ui.Image image) => image.width * image.height * 4;

  void _drop(ui.Image image) {
    _bytes -= _sizeOf(image);
    image.dispose();
  }

  /// Prefer keeping the window and live consumers. Enforce the budget even
  /// when it cannot fit the whole window. A drawing held on screen stays:
  /// dropping it would free none of its pixels.
  void _trim({
    bool all = false,
    int reserve = 0,
    PageRenderKey? protectThrough,
  }) {
    var used = _usedBytes + reserve;
    if (!all && used <= budgetBytes) return;
    for (final key in _images.keys.toList()) {
      if (!all && used <= budgetBytes) break;
      if (_near.contains(key) ||
          _consumers.containsKey(key) ||
          _held.containsKey(key)) {
        continue;
      }
      final image = _images.remove(key)!;
      used -= _sizeOf(image);
      _drop(image);
    }
    if (used <= budgetBytes) return;
    final order = {for (final (i, k) in _near.indexed) k: i};
    final farthest = _images.keys.toList()
      ..sort((a, b) => (order[b] ?? 999).compareTo(order[a] ?? 999));
    for (final key in farthest) {
      if (used <= budgetBytes) break;
      if (_held.containsKey(key)) continue;
      if (protectThrough != null &&
          (order[key] ?? 999) <= (order[protectThrough] ?? 999)) {
        continue;
      }
      final image = _images.remove(key)!;
      used -= _sizeOf(image);
      _drop(image);
    }
  }

  /// Shrink the window immediately and discard its old cache entries first.
  @override
  void didHaveMemoryPressure() {
    _budget.pressure(_clock.elapsed);
    _refreshWindow();
    _trim(all: true);
  }

  @visibleForTesting
  int get cachedCount => _images.length;

  /// Pages being drawn or waiting to be: background PDF work (the text
  /// index) waits while this is true.
  bool get busy => _running != null || _pending.isNotEmpty;
}
