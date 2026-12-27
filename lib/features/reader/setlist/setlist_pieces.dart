import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/setlist.dart';
import '../../../core/pdf/open_documents.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/pdf/page_shapes.dart';
import '../../../core/widgets/score_document.dart';
import 'document_window.dart';

/// Nearby documents are pinned while the reader uses them. Counts and
/// shapes outlive those pins, so eviction cannot move the seek bar.
class SetlistPieces extends ChangeNotifier
    with WidgetsBindingObserver
    implements OpenDocumentHolder {
  /// [open]: the slot of the piece being read, which stays in the order also
  /// once it's in the Trash.
  SetlistPieces(Setlist setlist, {int? open})
    : entries = _entriesOf(setlist, open: open) {
    _versions = [for (final s in scores) documentVersion(s)];
    WidgetsBinding.instance.addObserver(this);
    OpenDocuments.add(this);
    _library.addListener(_libraryChanged);
  }

  static List<({int slot, Score score})> _entriesOf(
    Setlist setlist, {
    int? open,
  }) {
    final entries = [
      for (final e in setlist.availableEntries)
        if (!Library.isMissing(e.score)) e,
    ];
    final id = setlist.scoreIds.elementAtOrNull(math.max(0, open ?? 0));
    if (open == null || open < 0 || id == null) return entries;
    if (!Library.shared.isTrashed(id)) return entries;
    final score = Library.shared.byId(id);
    if (Library.isMissing(score)) return entries;
    final at = entries.where((e) => e.slot < open).length;
    return entries..insert(at, (slot: open, score: score));
  }

  /// A piece went to the Trash as this was open, other than the one at slot
  /// [open].
  bool holdsTrashed({required int open}) => entries.any(
    (e) => e.slot != open && Library.shared.liveScore(e.score.id) == null,
  );

  /// A piece of [setlist] left out as this opened has its PDF now.
  bool lacksArrived(Setlist setlist) {
    final slots = {for (final e in entries) e.slot};
    return _entriesOf(setlist).any((e) => !slots.contains(e.slot));
  }

  final _library = Library.shared;

  /// The pieces in running order (scores no longer in the library, in the
  /// Trash, or whose PDF is missing, left out).
  final List<({int slot, Score score})> entries;
  late final scores = [for (final entry in entries) entry.score];
  late final _docs = List<PdfDocumentListenable?>.filled(scores.length, null);
  // Repeated entries can resolve to the same listenable. Give each
  // occurrence its own callback so evicting one cannot close the others.
  late final _listeners = List<VoidCallback>.generate(
    scores.length,
    (i) => () {
      final open = _docs[i];
      if (open == null) return;
      // Opened after all (Try again).
      if (open.document?.pages.isNotEmpty ?? false) _failed.remove(i);
      _loaded();
    },
  );
  late final _opening = List<Future<void>?>.filled(scores.length, null);

  /// Which pages of its PDF each entry showed when last looked at. Set as
  /// this opens: first read after an edit, it would already be the new one.
  late final List<DocumentVersion> _versions;
  bool _disposed = false;

  /// The files are closed for a moment ([OpenDocuments]).
  bool _closed = false;
  bool _notifyScheduled = false;
  bool _restRunning = false;
  List<int>? _pageStarts;

  final _resident = <int>{};
  final _failed = <int>{};
  final _loading = <int>{};
  final _pins = <int, int>{};
  final _shapes = <int, List<double>>{};
  final _pending = <int>[];
  Timer? _idle;
  int? focused;
  int _direction = 1;
  final _near = <int>[];
  // A quick reversal often crosses the same boundary again. Keep only
  // already-open neighbours from the last window until the next move.
  final _reversal = <int>{};
  bool _pressure = false;
  int _generation = 0;

  /// Entries whose pages were edited since: what's known of them is of the
  /// PDF before, so they open again.
  void _libraryChanged() {
    if (_disposed) return;
    final edited = <int>[];
    for (final (i, s) in scores.indexed) {
      final now = _library.tryById(s.id);
      if (now == null) continue;
      // Its title may be new.
      scores[i] = now;
      entries[i] = (slot: entries[i].slot, score: now);
      final version = documentVersion(now);
      if (version == _versions[i]) continue;
      _versions[i] = version;
      _docs[i]?.removeListener(_listeners[i]);
      _docs[i] = null;
      _opening[i] = null;
      _resident.remove(i);
      _loading.remove(i);
      _failed.remove(i);
      _shapes.remove(i);
      edited.add(i);
    }
    if (edited.isEmpty) return;
    for (final i in edited) {
      if (i == focused || _near.contains(i)) _open(i);
    }
    _loaded();
    if (focused != null) activity();
  }

  void focus(int index) {
    if (_disposed || focused == index || scores.isEmpty) return;
    _reversal.clear();
    if (focused case final previous?) {
      final delta = index - previous;
      if (!_pressure && delta == -_direction) {
        _reversal.addAll(_near.where(_resident.contains));
      }
      _direction = delta.sign;
    }
    focused = index;
    _requested = null;
    _generation++;
    _pending.clear();
    // Shown all the same, it's followed again, so that it's known here once
    // Try again opens it.
    if (_docs[index] == null) _failed.remove(index);
    _open(index);
    _planNear();
    _reversal.removeAll(_near);
    _reversal.remove(index);
    while (_reversal.length + _near.length > 7) {
      _reversal.remove(_reversal.last);
    }
    // Keep old documents until the previous widget tree releases its pages.
    SchedulerBinding.instance.addPostFrameCallback((_) => _trim());
    activity();
  }

  void _planNear({bool idle = false}) {
    if (_disposed || focused == null) return;
    _near
      ..clear()
      ..addAll(
        documentWindow(
          current: focused!,
          length: scores.length,
          direction: _direction,
          failed: failed,
          idle: idle,
          pressure: _pressure,
        ),
      );
    _fillNear();
  }

  void _fillNear() {
    if (_disposed) return;
    for (final i in _near) {
      // Keep one foreground request free for sudden jumps and swipes.
      if (_loading.length >= (_pressure ? 2 : 4)) break;
      _open(i);
    }
  }

  // A completed load is not proof that the shared PDF is still alive.
  // Reacquire once, then skip this entry if it still cannot open.
  Future<void> ensureAvailable(int i) async {
    if (_disposed || _closed || failed(i)) return;
    if (_docs[i] != null && documentAt(i) == null && !_loading.contains(i)) {
      _docs[i]?.removeListener(_listeners[i]);
      _docs[i] = null;
      _opening[i] = null;
    }
    prioritize(i);
    final open = _docs[i];
    await _opening[i];
    // Let go while waiting (a jump elsewhere), it hasn't failed.
    if (open == null || !identical(_docs[i], open)) return;
    if (!_disposed && open.document == null) {
      _failed.add(i);
      _loaded();
    }
  }

  void prioritize(int index) {
    if (index < 0 || index >= scores.length || failed(index)) {
      return;
    }
    _requested = index;
    _open(index);
  }

  int? _requested;

  void activity() {
    _idle?.cancel();
    _idle = Timer(const Duration(milliseconds: 550), () {
      _idle = null;
      if (_disposed || focused == null) return;
      _reversal.clear();
      _planNear(idle: true);
      _trim();
      unawaited(_openRest());
    });
  }

  @override
  void didHaveMemoryPressure() {
    _pressure = true;
    _reversal.clear();
    _planNear();
    _trim();
  }

  void _trim() {
    if (_disposed || focused == null) return;
    for (final i in _resident.toList()) {
      if (i == _requested) continue;
      if (i == focused ||
          _near.contains(i) ||
          _reversal.contains(i) ||
          _loading.contains(i) ||
          _pins.containsKey(i)) {
        continue;
      }
      _docs[i]?.removeListener(_listeners[i]);
      _docs[i] = null;
      _opening[i] = null;
      _resident.remove(i);
    }
  }

  @override
  void closeDocuments() {
    _closed = true;
    for (final (i, d) in _docs.indexed) {
      d?.removeListener(_listeners[i]);
      _docs[i] = null;
      _opening[i] = null;
    }
    _resident.clear();
    _loading.clear();
  }

  @override
  void reopenDocuments() {
    _closed = false;
    if (focused case final i?) _open(i);
    _planNear();
    _loaded();
    if (focused != null) activity();
  }

  /// A background consumer may outlive a turn. Pin until it finishes.
  Future<T?> use<T>(int i, Future<T> Function(PdfDocument) read) async {
    if (_disposed || failed(i)) return null;
    _pins[i] = (_pins[i] ?? 0) + 1;
    try {
      _open(i, background: i != focused && i != _requested);
      await _opening[i];
      final doc = documentAt(i);
      return _disposed || doc == null ? null : await read(doc);
    } finally {
      if (_pins[i] == 1) {
        _pins.remove(i);
      } else {
        _pins[i] = _pins[i]! - 1;
      }
      _trim();
    }
  }

  @protected
  PdfDocumentListenable resolve(Score score) =>
      scoreDocumentRef(score).resolveListenable();

  void _open(int i, {bool background = false}) {
    if (_disposed ||
        _closed ||
        i < 0 ||
        i >= scores.length ||
        _docs[i] != null ||
        failed(i)) {
      return;
    }
    _resident.add(i);
    _loading.add(i);
    final open = resolve(scores[i]);
    _docs[i] = open;
    open.addListener(_listeners[i]);
    // Opened progressively, only the first page is ready. Measure the rest
    // behind the visible page, for seek previews and the previous piece's
    // last page.
    Future<void> load() async {
      try {
        await open.load();
        final document = open.document;
        if (_disposed || document == null) return;
        await measurePages(document);
        if (_disposed || !identical(_docs[i], open)) return;
        // Laid out at its size next time, before it opens ([PageShapes]).
        PageShapes.remember(scores[i], document);
        _shapes.remove(i);
      } on Object {
        // No document: failed, below.
      } finally {
        // Not when its pages were edited meanwhile: it opens again.
        if (_disposed || identical(_docs[i], open)) {
          if (open.document == null || open.document!.pages.isEmpty) {
            _failed.add(i);
          }
          _loading.remove(i);
          if (failed(i) && _near.contains(i)) {
            _planNear(idle: _idle == null);
          } else {
            _fillNear();
          }
          _trim();
          _loaded();
        }
      }
    }

    _opening[i] = background ? Pdfrx.runAsBackgroundWork(load) : load();
  }

  // One background measurement at a time, ordered outwards from the
  // current entry. A jump invalidates the pending queue in one operation.
  Future<void> _openRest() async {
    if (_restRunning || focused == null) return;
    _restRunning = true;
    final generation = _generation;
    try {
      if (_pending.isEmpty && !ready) {
        for (var d = scores.length - 1; d > 0; d--) {
          for (final i in [
            focused! - d * _direction,
            focused! + d * _direction,
          ]) {
            if (i >= 0 && i < scores.length && !failed(i) && pagesIn(i) == 0) {
              _pending.add(i);
            }
          }
        }
      }
      while (!_disposed &&
          _idle == null &&
          generation == _generation &&
          _pending.isNotEmpty) {
        final i = _pending.removeLast();
        if (pagesIn(i) != 0 || failed(i)) continue;
        _open(i, background: true);
        await _opening[i];
      }
    } finally {
      _restRunning = false;
      if (!_disposed && generation != _generation && _idle == null) activity();
    }
  }

  /// A piece opened or was measured. Page counts are worked out again at
  /// once; listeners hear once this frame.
  void _loaded() {
    if (_disposed) return;
    _pageStarts = null;
    _ready = null;
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  /// Position of [score] in the running order (-1 if it isn't there).
  int indexOf(Score score) => scores.indexWhere((s) => s.id == score.id);

  /// Piece [i]'s document, once it's open.
  PdfDocument? documentAt(int i) =>
      i < 0 || i >= _docs.length ? null : _docs[i]?.document;

  /// Piece [i]'s PDF tried to open and wouldn't: it has no pages, and
  /// turns pass over it, as they do a missing one.
  bool failed(int i) =>
      _failed.contains(i) ||
      (i >= 0 &&
          i < _docs.length &&
          _docs[i]?.document == null &&
          _docs[i]?.error != null);

  bool? _ready;
  bool get ready =>
      _ready ??= Iterable<int>.generate(_docs.length)
          .every((i) => pagesIn(i) > 0 || failed(i));

  /// Piece [i]'s page shapes from before ([PageShapes]), while its PDF
  /// isn't open and measured yet; null once it is, or if they aren't known.
  List<double>? shapesAt(int i) {
    if (i < 0 || i >= scores.length || failed(i)) return null;
    final document = documentAt(i);
    if (document != null && pagesMeasured(document)) return null;
    final cached = _shapes[i] ?? PageShapes.of(scores[i]);
    if (cached != null) _shapes[i] = cached;
    return cached;
  }

  /// Pages in piece [i] (zero while unknown).
  int pagesIn(int i) =>
      failed(i) ? 0 : documentAt(i)?.pages.length ?? shapesAt(i)?.length ?? 0;

  List<int> get _starts => _pageStarts ??= _buildPageStarts();

  List<int> _buildPageStarts() {
    var total = 0;
    return [0, for (var i = 0; i < scores.length; i++) total += pagesIn(i)];
  }

  /// The setlist-wide index of piece [piece]'s first page.
  int startOf(int piece) => _starts[piece.clamp(0, scores.length)];

  /// Pages in the whole setlist.
  int get pageCount => _starts.last;

  /// The piece, and the page in it, of setlist-wide page [page].
  ({int piece, int page}) locate(int page) {
    final starts = _starts;
    var low = 0;
    var high = scores.length - 1;
    if (page >= starts.last) {
      return (piece: high, page: (pagesIn(high) - 1).clamp(0, 1 << 30));
    }
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (page < starts[mid + 1]) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return (piece: low, page: page - starts[low]);
  }

  @override
  void dispose() {
    _disposed = true;
    _idle?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    OpenDocuments.remove(this);
    _library.removeListener(_libraryChanged);
    for (final (i, d) in _docs.indexed) {
      d?.removeListener(_listeners[i]);
    }
    super.dispose();
  }
}
