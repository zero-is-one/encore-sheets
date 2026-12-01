import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/pdf_pages.dart';

/// Draws page [pageNumber] (1-based) of the score's PDF. Injected by tests
/// so they can skip PDF rendering.
typedef PageThumbBuilder = Widget Function(
  BuildContext context,
  int pageNumber,
);

/// One page in the editor: which source page it shows, how it's rotated,
/// and, for inserted pages, where it came from.
@immutable
class PageEntry {
  const PageEntry({
    required this.id,
    required this.sourcePage,
    this.quarterTurns = 0,
    this.sourceLabel,
    this.source = 'self',
  });

  /// Where the page comes from: 'self' (this score), `'score:<id>'` or a
  /// picked file's key.
  final String source;

  bool get isOwn => source == 'self';

  /// Stable identity while pages move around.
  final int id;

  /// 1-based page number in the source.
  final int sourcePage;

  /// Clockwise quarter turns, 0–3.
  final int quarterTurns;

  /// Source name for pages inserted from elsewhere ("Für Elise"); null for
  /// this score's own pages.
  final String? sourceLabel;

  /// Placeholder text for inserted pages ("Für Elise p.1").
  String? placeholder(AppLocalizations l10n) => switch (sourceLabel) {
    final label? => l10n.pagesPlaceholder(label, sourcePage),
    null => null,
  };

  PageEntry copyWith({int? id, int? quarterTurns}) => PageEntry(
    id: id ?? this.id,
    sourcePage: sourcePage,
    quarterTurns: quarterTurns ?? this.quarterTurns,
    sourceLabel: sourceLabel,
    source: source,
  );
}

/// The page list being rearranged, plus the selection. The screen writes
/// it back to the score's PDF when done ([picks], [order]).
class PageEditorModel extends ChangeNotifier {
  PageEditorModel({required int pageCount, required this.scoreTitle})
    : _pages = [
        for (var i = 1; i <= pageCount; i++) PageEntry(id: i, sourcePage: i),
      ],
      _nextId = pageCount + 1,
      _original = pageCount;

  final String scoreTitle;
  final int _original;
  final List<PageEntry> _pages;
  final Set<int> _selected = {};
  int _nextId;

  List<PageEntry> get pages => List.unmodifiable(_pages);
  Set<int> get selected => Set.unmodifiable(_selected);
  int get selectedCount => _selected.length;
  bool isSelected(int id) => _selected.contains(id);

  void toggle(int id) {
    if (!_selected.remove(id)) _selected.add(id);
    notifyListeners();
  }

  void clearSelection() {
    _selected.clear();
    notifyListeners();
  }

  /// Rotates the selected pages by [delta] quarter turns (−1 left, 1 right).
  void rotateSelected(int delta) {
    for (final (i, p) in _pages.indexed) {
      if (_selected.contains(p.id)) {
        _pages[i] = p.copyWith(quarterTurns: (p.quarterTurns + delta) % 4);
      }
    }
    notifyListeners();
  }

  /// Puts a copy right after each selected page; the copies stay unselected.
  void duplicateSelected() {
    for (var i = _pages.length - 1; i >= 0; i--) {
      final p = _pages[i];
      if (_selected.contains(p.id)) {
        _pages.insert(i + 1, p.copyWith(id: _nextId++));
      }
    }
    notifyListeners();
  }

  void deleteSelected() {
    _pages.removeWhere((p) => _selected.contains(p.id));
    _selected.clear();
    notifyListeners();
  }

  /// 1-based positions of the selected pages, in order.
  List<int> get selectedPositions => [
    for (final (i, p) in _pages.indexed)
      if (_selected.contains(p.id)) i + 1,
  ];

  /// Name the selection would get as its own score:
  /// "Minuet in G Major (pages 2–3)". Saved as the new score's title (user
  /// data, renamable), so it stays in English.
  String get extractName {
    final pos = selectedPositions;
    if (pos.isEmpty) return scoreTitle;
    if (pos.length == 1) return '$scoreTitle (page ${pos.first})';
    final contiguous = pos.last - pos.first == pos.length - 1;
    final range = contiguous ? '${pos.first}–${pos.last}' : pos.join(', ');
    return '$scoreTitle (pages $range)';
  }

  /// The selected pages, as picks for a new PDF.
  List<PagePick> get selectedPicks => [
    for (final p in _pages)
      if (_selected.contains(p.id)) p.pick,
  ];

  /// Every page in order, as picks for the rewritten PDF.
  List<PagePick> get picks => [for (final p in _pages) p.pick];

  /// For each page now, the 0-based page of this score it shows (null for
  /// inserted pages): ink and marks follow their pages.
  List<int?> get order => [
    for (final p in _pages) p.isOwn ? p.sourcePage - 1 : null,
  ];

  /// Anything moved, turned, added or removed.
  bool get changed {
    if (_pages.length != _original) return true;
    for (final (i, p) in _pages.indexed) {
      if (!p.isOwn || p.sourcePage != i + 1 || p.quarterTurns != 0) {
        return true;
      }
    }
    return false;
  }

  /// Toast text after extracting the selection to a new score; clears the
  /// selection.
  String extractSelected(AppLocalizations l10n) {
    final message = l10n.pagesExtracted(selectedCount, extractName);
    _selected.clear();
    notifyListeners();
    return message;
  }

  /// Moves page [id] so it sits before the page now at [insertAt] (0..length).
  void move(int id, int insertAt) {
    final from = _pages.indexWhere((p) => p.id == id);
    if (from < 0) return;
    var to = insertAt.clamp(0, _pages.length);
    if (from < to) to--;
    if (from == to) return;
    _pages.insert(to, _pages.removeAt(from));
    notifyListeners();
  }

  /// Inserts [count] placeholder pages from [sourceLabel], after the last
  /// selected page or at the end. Returns how many were added.
  int insertFrom(String sourceLabel, int count, {String source = 'other'}) {
    final positions = selectedPositions;
    var at = positions.isEmpty ? _pages.length : positions.last;
    for (var p = 1; p <= count; p++) {
      _pages.insert(
        at++,
        PageEntry(
          id: _nextId++,
          sourcePage: p,
          sourceLabel: sourceLabel,
          source: source,
        ),
      );
    }
    notifyListeners();
    return count;
  }
}

extension on PageEntry {
  PagePick get pick =>
      (source: source, page: sourcePage, quarterTurns: quarterTurns);
}
