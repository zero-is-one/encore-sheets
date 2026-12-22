import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/midi/midi_message.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/window_mode.dart';
import '../score_view/score_layout.dart';
import 'bookmark.dart';
import 'bookmark_import.dart';
import 'bookmark_items.dart';
import 'button_action.dart';
import 'page_analysis.dart';
import 'piece_pages.dart';
import 'practice_notes.dart';
import 'score_marks_json.dart';

export 'bookmark.dart';
export 'button_action.dart';
export 'practice_notes.dart';

/// A repeat or coda jump: tapping its start marker on page [from] at [at]
/// (page fractions) jumps to page [to], with [landing] near the top of
/// the screen. Drawn as a numbered circle in [color] at both ends; [size]
/// is its radius on screen (null: the app's default, [LinkLook.size]).
/// The score's list order is the order "next link" follows.
class JumpLink {
  JumpLink({
    required this.label,
    required this.from,
    required this.at,
    required this.to,
    this.landing = const Offset(0.08, 0.1),
    this.color = EncoreColors.amber,
    this.size,
  });

  String label;
  int from;
  Offset at;
  int to;
  Offset landing;
  Color color;
  double? size;
}

/// A tappable button placed on a page.
class PageButton {
  PageButton({
    required this.page,
    required this.at,
    required this.label,
    required this.action,
    this.color = EncoreColors.sky,
    this.value = '',
    this.size = ButtonSize.medium,
    this.wait = 0,
    this.waitUnit = WaitUnit.seconds,
    List<MidiMessage>? midi,
  }) : midi = midi ?? [];

  int page;
  Offset at;
  String label;
  ButtonAction action;
  Color color;
  ButtonSize size;

  /// The action's setting (see [ButtonAction.value]): a tempo, a pitch,
  /// a written note, a page number, a web address, a file path, a start
  /// time or a score.
  String value;

  /// How long it waits after a tap before it acts, in [waitUnit]s (0: it
  /// acts at once). Kept, but not used, while its action can't wait.
  int wait;
  WaitUnit waitUnit;

  bool get waits => wait > 0 && action.canWait;

  /// The messages [ButtonAction.midi] sends, in order.
  final List<MidiMessage> midi;
}

/// A region of printed music ([rect] on page [from], in page fractions)
/// pasted on [page] with its top-left at [at].
class PastedMusic {
  PastedMusic({
    required this.from,
    required this.rect,
    required this.page,
    required this.at,
  });

  final int from;
  final Rect rect;
  int page;
  Offset at;
}

/// Link colours, taken in turn as links are added ([nextLinkColor]).
const linkColors = [
  Color(0xFFF5B841),
  Color(0xFF38BDF8),
  Color(0xFF34D399),
  Color(0xFFFB7185),
  Color(0xFFA78BFA),
  Color(0xFFF97316),
  Color(0xFF22D3EE),
  Color(0xFFA3E635),
  Color(0xFFF472B6),
  Color(0xFF818CF8),
  Color(0xFFFACC15),
  Color(0xFF2DD4BF),
];

/// The colour for a score's next link, after the [count] it has.
Color nextLinkColor(int count) => linkColors[count % linkColors.length];

/// Colours offered for bookmarks and buttons.
const markColors = [
  EncoreColors.amber,
  EncoreColors.sky,
  EncoreColors.emerald,
  EncoreColors.rose,
  Color(0xFFA78BFA),
];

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
    if (json == null) return ScoreMarks._(id);
    final m = marksFromJson(id, json);
    return m..ownedPieces.addAll(pieceUids(m));
  });

  /// Forgets loaded marks (after a restore).
  static void clearCache() => _all.clear();

  /// Forgets score [id]'s loaded marks: the score is gone, or they were
  /// written behind this.
  static void forget(int id) => _all.remove(id);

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
  void saveMarks() => AppStorage.write('marks/$id', marksToJson(this));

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
    if (!WindowMode.scoreWindow) syncBookmarkItems(this, order: order);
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
