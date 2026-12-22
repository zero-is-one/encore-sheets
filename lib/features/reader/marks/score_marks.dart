import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/window_mode.dart';
import '../score_view/score_layout.dart';
import 'bookmark.dart';
import 'bookmark_import.dart';
import 'bookmark_items.dart';
import 'button_action.dart';
import 'mark_models.dart';
import 'page_analysis.dart';
import 'piece_pages.dart';
import 'practice_notes.dart';
import 'score_marks_json.dart';

export 'bookmark.dart';
export 'button_action.dart';
export 'mark_models.dart';
export 'practice_notes.dart';

/// Bookmarks, jump links, on-page buttons, half-page splits and practice
/// notes of one score ([of]), saved to `marks/<id>.json` on every [changed].
class ScoreMarks extends ChangeNotifier with ScoreNotes {
  ScoreMarks._(this.id);

  /// No marks yet (for loading).
  factory ScoreMarks.empty(int id) => ScoreMarks._(id);

  /// The sample marks, for the in-memory sample library.
  factory ScoreMarks._sample(int id) => ScoreMarks._(id)
    ..bookmarks.addAll([
      for (final (i, t) in sampleBookmarks.indexed)
        Bookmark(title: t, start: i, color: markColors[i % 4]),
    ])
    ..links.add(
      JumpLink(
        label: 'D.C. al Fine',
        from: 3,
        at: const Offset(0.78, 0.9),
        to: 0,
      ),
    )
    ..buttons.add(
      PageButton(
        page: 0,
        at: const Offset(0.82, 0.045),
        label: '♩ = 108',
        action: ButtonAction.tempo,
        value: '108',
      ),
    );

  static final _all = <int, ScoreMarks>{};

  /// The marks of score [id]: saved ones, or the sample marks when
  /// nothing is saved to disk.
  static ScoreMarks of(int id) => _all.putIfAbsent(id, () {
    if (!AppStorage.persistent) return ScoreMarks._sample(id);
    final json = AppStorage.read('marks/$id');
    final m = marksFromJson(id, json ?? const {})..saved = json;
    onRead?.call(m);
    return m..ownedPieces.addAll(pieceUids(m));
  });

  /// The marks loaded so far.
  static List<ScoreMarks> get loaded => [..._all.values];

  /// Forgets loaded marks: sync or a restore wrote behind them. Marks in
  /// use that are still as saved stay (an edit about to be saved, too);
  /// marks that changed are read again, with what wasn't saved yet put in
  /// them. The old ones save nothing any more ([_drop]).
  static void clearCache() {
    final had = [..._all.values];
    _all.clear();
    for (final m in had) {
      if (!AppStorage.persistent || !m._inUse) {
        m._drop();
        continue;
      }
      final now = AppStorage.read('marks/${m.id}');
      if (m._said(now) == m._said(m.saved)) {
        _all[m.id] = m;
        continue;
      }
      if (now != null) of(m.id)._takeOver(m);
      m._drop();
    }
    onReread?.call();
  }

  /// Forgets score [id]'s loaded marks: the score is gone, or its id is
  /// another's now.
  static void forget(int id) => _all.remove(id)?._drop();

  /// The marks as last read or saved (in a score window, as the main app
  /// last had them); null when there were none.
  Map<String, Object?>? saved;

  /// Marks [j] as text, to tell whether they changed.
  String _said(Map<String, Object?>? j) =>
      jsonEncode(marksToJson(marksFromJson(id, j ?? const {})));

  /// Shown somewhere, or holding what isn't saved yet.
  bool get _inUse =>
      hasListeners ||
      typing ||
      _zoomSave != null ||
      findingZones ||
      cutting != null ||
      noteDraft.isNotEmpty;

  /// Forgotten ([clearCache], [forget]): another holds this score's marks,
  /// and these would be saved over them.
  bool _dropped = false;

  void _drop() {
    _dropped = true;
    _zoomSave?.cancel();
    _zoomSave = null;
    dropTyped();
    _endZoneSearch();
  }

  /// Goes on from [old], which was changed behind: what wasn't saved there
  /// yet (notes being typed, zooms, a cut not pasted) is put in these.
  void _takeOver(ScoreMarks old) {
    final was = marksFromJson(id, old.saved ?? const {});
    takeOverNotes(old, was.notes);
    cutting = old.cutting;
    if (old._zoomSave == null) return;
    for (final (now, mine, before) in [
      (zooms, old.zooms, was.zooms),
      (landscapeZooms, old.landscapeZooms, was.landscapeZooms),
    ]) {
      String? say(PageZoom? z) => z == null ? null : jsonEncode(z.toJson());
      for (final p in {...mine.keys, ...before.keys}) {
        if (say(mine[p]) == say(before[p])) continue;
        final z = mine[p];
        z == null ? now.remove(p) : now[p] = z;
      }
    }
    zoomed();
  }

  int revision = 0;
  final int id;
  final List<Bookmark> bookmarks = [];

  /// The pieces (uids) that had a bookmark here when the library's items
  /// were last in line with them ([syncBookmarkItems]).
  final Set<String> ownedPieces = {};
  final List<JumpLink> links = [];
  final List<PageButton> buttons = [];

  /// Printed music copied from one page and pasted on another, and boxes
  /// cut out of the printed music (painted over in the paper colour).
  final List<PastedMusic> pastes = [];
  final List<({int page, Rect rect})> cuts = [];

  /// Printed music cut and not pasted yet: gone from the page, but not
  /// saved, so it's back if it never is (see [takeBackCut]).
  ({int page, Rect rect})? cutting;

  /// Cuts [box] out of the printed music, to be pasted.
  void cutPrinted(({int page, Rect rect}) box) {
    cutting = box;
    revision++;
    notifyListeners();
  }

  /// Pastes [p], keeping the cut it's from, if it was cut.
  void pastePrinted(PastedMusic p) {
    pastes.add(p);
    if (cutting case final c? when c == (page: p.from, rect: p.rect)) {
      cuts.add(c);
      cutting = null;
    }
    changed();
  }

  /// Puts back [box], cut from score [id] and never pasted.
  static void takeBackCut(int id, ({int page, Rect rect}) box) {
    final m = _all[id];
    if (m == null || m.cutting != box) return;
    m.cutting = null;
    m.revision++;
    // The reader may be closing: not while its widgets are taken down.
    final binding = WidgetsBinding.instance;
    binding.schedulerPhase == SchedulerPhase.persistentCallbacks
        ? binding.addPostFrameCallback((_) => m.notifyListeners())
        : m.notifyListeners();
  }

  /// Reflow: the systems found on each page (page fractions, top to
  /// bottom), detected from the rendered page (see `detectSystems`) or
  /// set by hand. [zonesOf] falls back to an even guess.
  final Map<int, List<Rect>> zones = {};

  /// Per-page crop (page fractions) and straightening (degrees), applied
  /// when the page is drawn.
  final Map<int, Rect> crops = {};
  final Map<int, double> angles = {};

  /// Five even bands: a page's zones until its systems are found.
  static final _guess = [
    for (var i = 0; i < 5; i++)
      Rect.fromLTWH(0.05, 0.13 + i * 0.165, 0.9, 0.15),
  ];

  /// [page]'s zones, stored (the even guess when it has none) so the zone
  /// editor can change them in place.
  List<Rect> zonesOf(int page) => zones.putIfAbsent(page, () => [..._guess]);

  /// [page]'s zones to show, the even guess when it has none. Unlike
  /// [zonesOf] it stores nothing, so [detectZones] still looks at the page.
  List<Rect> shownZonesOf(int page) => zones[page] ?? _guess;

  /// Reflow's search for systems ([detectZones]): how many of the pages it
  /// is looking at are done, while it runs; null otherwise.
  final zoneSearch = ValueNotifier<({int done, int total})?>(null);

  /// Pages [detectZones] hasn't reached yet: Reflow leaves them out.
  final Set<int> _zonesPending = {};

  /// Pages looked at since the app started where no systems were found:
  /// not looked at again until the next start.
  final Set<int> _noSystems = {};

  bool zonesPending(int page) => _zonesPending.contains(page);

  /// Some page after [page] is still waiting for [detectZones].
  bool zonesPendingAfter(int page) => _zonesPending.any((p) => p > page);

  /// A search for systems is running ([detectZones]).
  bool get findingZones => _zonesPending.isNotEmpty;

  /// No systems found or set for [page] yet. A stored even guess counts as
  /// none: older versions stored it before the page was looked at.
  bool _needsZones(int page) => switch (zones[page]) {
    _ when _noSystems.contains(page) => false,
    null => true,
    final z => listEquals(z, _guess),
  };

  /// Finds the systems on every page of [doc] that has none yet (Reflow):
  /// page [from] first, then on to the end, then the pages before it, so
  /// the music where the reader is shows first. Reports each page as it's
  /// done ([zoneSearch], and a new [revision]) and saves once at the end.
  /// Does nothing while one is already looking through [doc]; one looking
  /// through a document from before stops. A page that can't be drawn (its
  /// document was closed) is left to be looked at next time.
  Future<void> detectZones(PdfDocument doc, {int from = 0}) async {
    final n = doc.pages.length;
    if (n == 0 || (findingZones && identical(doc, _zoneDoc))) return;
    _endZoneSearch();
    final start = from.clamp(0, n - 1);
    final todo = [
      for (var i = 0; i < n; i++)
        if (_needsZones((start + i) % n)) (start + i) % n,
    ];
    if (todo.isEmpty) return;
    _zonesPending.addAll(todo);
    _zoneDoc = doc;
    final search = ++_zoneSearches;
    // Called while the reader builds: a new revision, so what it shows
    // leaves these pages out, but no notice.
    revision++;
    zoneSearch.value = (done: 0, total: todo.length);
    try {
      for (final (i, p) in todo.indexed) {
        final systems = await detectSystems(doc.pages[p]);
        if (search != _zoneSearches) return;
        if (systems == null || !_needsZones(p)) {
          // Not drawn, or set by hand in the zone editor meanwhile: kept.
        } else if (systems.isEmpty) {
          zones.remove(p);
          _noSystems.add(p);
        } else {
          zones[p] = systems;
        }
        _zonesPending.remove(p);
        zoneSearch.value = (done: i + 1, total: todo.length);
        revision++;
        notifyListeners();
      }
    } finally {
      if (search == _zoneSearches) {
        _endZoneSearch();
        changed();
      }
    }
  }

  /// The document being looked through, and a number for each search: one
  /// that isn't the last has been stopped.
  PdfDocument? _zoneDoc;
  int _zoneSearches = 0;

  void _endZoneSearch() {
    _zoneSearches++;
    _zoneDoc = null;
    _zonesPending.clear();
    zoneSearch.value = null;
  }

  /// Reset in the zone editor: drops [page]'s zones and looks for its
  /// systems again (the even guess when none are found).
  Future<void> redetectPage(PdfDocument doc, int page) async {
    final systems = await detectSystems(doc.pages[page]);
    if (systems == null) return;
    systems.isEmpty ? zones.remove(page) : zones[page] = systems;
    changed();
  }

  /// Half-page split of each page, as a fraction of its height.
  final Map<int, double> splits = {};

  /// Pages that turn whole with Stop at splits on: no stop at their split.
  final Set<int> noStops = {};

  /// Each page's zoom, where it was zoomed (single pages turned whole),
  /// kept apart for each orientation: a page zoomed upright isn't at that
  /// zoom sideways. [zooms] is upright (and zooms saved before there were
  /// two), [landscapeZooms] sideways.
  final Map<int, PageZoom> zooms = {};
  final Map<int, PageZoom> landscapeZooms = {};

  /// The zooms for the view's orientation.
  Map<int, PageZoom> zoomsFor({required bool landscape}) =>
      landscape ? landscapeZooms : zooms;

  static const defaultSplit = 0.5;
  double splitOf(int page) => splits[page] ?? defaultSplit;

  /// Whether a turn stops at [page]'s split ([noStops]).
  bool stopsAt(int page) => !noStops.contains(page);

  /// The bookmark covering 0-based [page]: one whose range holds it, else
  /// the last one starting on or before it.
  String? bookmarkAt(int page) {
    Bookmark? best;
    for (final b in bookmarks) {
      final end = b.end ?? b.start;
      if (b.start <= page && page <= end) return b.title;
      if (b.start <= page && (best == null || b.start > best.start)) best = b;
    }
    return best?.title;
  }

  /// Moves every mark to follow its page after a page edit: [order] lists,
  /// for each new page, the old page it shows (null for inserted pages).
  /// Marks on deleted pages go (a bookmark once none of its pages is left);
  /// a page shown twice keeps its marks on the first copy.
  void remapPages(List<int?> order) {
    cutting = null;
    final to = <int, int>{};
    for (final (i, from) in order.indexed) {
      if (from != null) to.putIfAbsent(from, () => i);
    }
    bookmarks.removeWhere((b) {
      final range = movedRange(b.start, b.last, order);
      if (range == null) return true;
      b.start = range.start;
      if (b.end != null) b.end = range.end;
      return false;
    });
    links.removeWhere((l) => to[l.from] == null || to[l.to] == null);
    for (final l in links) {
      l
        ..from = to[l.from]!
        ..to = to[l.to]!;
    }
    buttons.removeWhere((b) => to[b.page] == null);
    for (final b in buttons) {
      b.page = to[b.page]!;
      // A "Go to page" button follows its page too (it stays put if the
      // page went).
      if (b.action == ButtonAction.page) {
        if (int.tryParse(b.value.trim()) case final n? when n > 0) {
          if (to[n - 1] case final p?) b.value = '${p + 1}';
        }
      }
    }
    remapNotes(to);
    final keptPastes = [
      for (final p in pastes)
        if ((to[p.from], to[p.page]) case (final from?, final page?))
          PastedMusic(from: from, rect: p.rect, page: page, at: p.at),
    ];
    pastes
      ..clear()
      ..addAll(keptPastes);
    final keptCuts = [
      for (final c in cuts)
        if (to[c.page] case final p?) (page: p, rect: c.rect),
    ];
    cuts
      ..clear()
      ..addAll(keptCuts);
    Map<int, T> move<T>(Map<int, T> m) => {
      for (final e in m.entries) ?to[e.key]: e.value,
    };
    final z = move(zones);
    final c = move(crops);
    final a = move(angles);
    angles
      ..clear()
      ..addAll(a);
    final s = move(splits);
    final zm = move(zooms);
    zooms
      ..clear()
      ..addAll(zm);
    final lz = move(landscapeZooms);
    landscapeZooms
      ..clear()
      ..addAll(lz);
    zones
      ..clear()
      ..addAll(z);
    crops
      ..clear()
      ..addAll(c);
    splits
      ..clear()
      ..addAll(s);
    final ns = {for (final p in noStops) ?to[p]};
    noStops
      ..clear()
      ..addAll(ns);
    _noSystems.clear();
    _endZoneSearch();
    changed(order: order);
  }

  /// A mark is being dragged: repaints without saving yet (call
  /// [changed] when it lets go).
  void moving() => notifyListeners();

  /// A page's zoom ([zooms], [landscapeZooms]) changed: saved shortly,
  /// once for a run of pinches, without notifying. The view showing the
  /// page already shows it, and nothing else drawn depends on it, so the
  /// reader needn't build again.
  void zoomed() {
    _zoomSave?.cancel();
    _zoomSave = Timer(const Duration(milliseconds: 600), () {
      _zoomSave = null;
      saveMarks();
    });
  }

  @override
  void saveMarks() {
    if (_dropped) return;
    // The main app saves a score window's.
    if (WindowMode.scoreWindow) return;
    AppStorage.write('marks/$id', saved = marksToJson(this));
    onSaved?.call(this);
  }

  /// Told, for the score windows open (`ScoreWindowLink`): in the main app
  /// of marks saved, and of all loaded ones being read again
  /// ([clearCache]); in a score window, of marks read.
  static void Function(ScoreMarks marks)? onSaved;
  static void Function()? onReread;
  static void Function(ScoreMarks marks)? onRead;

  Timer? _zoomSave;

  /// Call after changing any mark: saves, brings the library's items in
  /// line with the bookmarks, and notifies. A score window saves nothing
  /// and makes no items: the main app does both once handed the bookmarks
  /// ([bookmarksChanged]). [order]: the page edit this is for
  /// ([remapPages]).
  void changed({List<int?>? order}) {
    _zoomSave?.cancel();
    _zoomSave = null;
    revision++;
    saveMarks();
    if (!WindowMode.scoreWindow && !_dropped) {
      syncBookmarkItems(this, order: order);
    }
    notifyListeners();
  }

  /// Where a score window hands its bookmark edits, for the main app to
  /// save (`ScoreWindowLink`); null in the main app. [songbook] holds the
  /// details for the items a songbook index adds, by bookmark index.
  static void Function(ScoreMarks marks, {Map<int, IndexRow>? songbook})? relay;

  /// Call after changing [bookmarks]: [changed], and in a score window,
  /// hands them to the main app ([relay]).
  void bookmarksChanged({Map<int, IndexRow>? songbook}) {
    changed();
    relay?.call(this, songbook: songbook);
  }

  /// Takes [list] as the bookmarks, without saving: the main app's copy,
  /// once it has saved them (or another window changed them). Updated in
  /// place ([mergeBookmarks]), so a bookmark being edited stays on screen.
  void adoptBookmarks(List<Bookmark> list) {
    mergeBookmarks(bookmarks, list);
    revision++;
    notifyListeners();
  }
}
