import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../sync/local/section_stamper.dart';
import 'page_analysis.dart';

/// What a score's marks (`ScoreMarks`) keep of how its pages look: the
/// systems Reflow found on them, crops and straightening.
mixin ScoreZones on ChangeNotifier {
  int get revision;
  set revision(int value);

  /// Saves the score's marks and notifies.
  void changed();

  @protected
  void saveMarks();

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

  /// Pages [detectZones] is done with since the app started.
  final Set<int> _looked = {};

  /// [page]'s zones may be those an older version found, which are looked
  /// for again ([refindSystems]).
  bool _maybeOld(PdfPage pdf, int page) =>
      !_looked.contains(page) &&
      maybeWhiteSpaceBands(pdf, zones[page] ?? const []);

  /// Finds the systems on every page of [doc] that has none yet, or those of
  /// an older version (Reflow): page [from] first, then on to the end, then
  /// the pages before it, so the music where the reader is shows first. Reports each page as it's
  /// done ([zoneSearch], and a new [revision]) and saves once at the end.
  /// Does nothing while one is already looking through [doc]; one looking
  /// through a document from before stops. A page that can't be drawn (its
  /// document was closed) is left to be looked at next time.
  Future<void> detectZones(PdfDocument doc, {int from = 0}) async {
    final n = doc.pages.length;
    if (n == 0 || (findingZones && identical(doc, _zoneDoc))) return;
    endZoneSearch();
    final start = from.clamp(0, n - 1);
    final todo = [
      for (var i = 0; i < n; i++)
        if ((start + i) % n case final p
            when _needsZones(p) || _maybeOld(doc.pages[p], p))
          p,
    ];
    if (todo.isEmpty) return;
    _zonesPending.addAll(todo);
    _zoneDoc = doc;
    final search = ++_zoneSearches;
    // Called while the reader builds: a new revision, so what it shows
    // leaves these pages out, but no notice.
    revision++;
    zoneSearch.value = (done: 0, total: todo.length);
    // What page [p] had, and what was found on it.
    Future<(List<Rect>?, List<Rect>?)> look(int p) async {
      final had = _needsZones(p) ? null : [...zones[p]!];
      final page = doc.pages[p];
      return (
        had,
        had == null
            ? await detectSystems(page)
            : await refindSystems(page, had),
      );
    }

    try {
      var ahead = look(todo.first);
      for (final (i, p) in todo.indexed) {
        final here = ahead;
        // The next page is drawn while this one's staves are looked for.
        if (i + 1 < todo.length) ahead = look(todo[i + 1])..ignore();
        final (had, systems) = await here;
        if (search != _zoneSearches) return;
        if (systems != null) _looked.add(p);
        if (systems == null || !(_needsZones(p) || listEquals(zones[p], had))) {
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
        endZoneSearch();
        // Found by looking, they're no edit: dated, they'd win over marks
        // made on another device.
        revision++;
        SectionStamper.quietlySync(saveMarks);
        notifyListeners();
      }
    }
  }

  /// Drops what was measured from the pages (crops, straightening, the
  /// systems found or not found), for another PDF. False: there was nothing.
  bool dropMeasured() {
    final had =
        crops.isNotEmpty ||
        angles.isNotEmpty ||
        zones.isNotEmpty ||
        _noSystems.isNotEmpty ||
        findingZones;
    crops.clear();
    angles.clear();
    zones.clear();
    forgetZoneSearch();
    return had;
  }

  /// The document being looked through, and a number for each search: one
  /// that isn't the last has been stopped.
  PdfDocument? _zoneDoc;
  int _zoneSearches = 0;

  @protected
  void endZoneSearch() {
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

  /// Every page may be looked at again, and a search under way stops.
  void forgetZoneSearch() {
    _noSystems.clear();
    _looked.clear();
    endZoneSearch();
  }
}
