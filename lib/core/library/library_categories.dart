part of 'library.dart';

/// Categories: each library has its own ([MusicLibrary.categories]), such
/// as Instrument (Piano, Violin…) or Age group, and each score picks its
/// values in them ([Score.categories]). Filters shows a section per
/// category. Categories are part of the library, so they sync with it and
/// each change counts as an edit of it; renaming or removing a value
/// edits the scores that have it.
extension LibraryCategories on Library {
  /// The library whose categories the menus show and edit: the current
  /// one, or the only one. Null in All Libraries.
  MusicLibrary? get categoriesLibrary =>
      hasOneLibrary ? _libraries.first : currentLibrary;

  /// The categories the menus use: [categoriesLibrary]'s. In All
  /// Libraries, every library's, one named like an earlier one merged
  /// into it (its values added, its uid kept as the first one's).
  ///
  /// Worked out once while the libraries stay as they are: rows and
  /// filters ask for it per score.
  List<ScoreCategory> get visibleCategories {
    _indexCategories();
    return _ix.visibleCats;
  }

  /// Rebuilds [visibleCategories] and the uid index once the libraries
  /// (replaced, never changed in place) or the current one moved on.
  void _indexCategories() {
    if (identical(_ix.catsFor, _libraries) && _ix.catsCurrent == _current) {
      return;
    }
    _ix.catsFor = _libraries;
    _ix.catsCurrent = _current;
    _ix.visibleCats = _mergedCategories();
    final byUid = <String, ScoreCategory>{};
    for (final l in _libraries) {
      for (final c in l.categories) {
        byUid.putIfAbsent(c.uid, () => c);
      }
    }
    _ix.catByUid = byUid;
    _ix.alike = {};
  }

  List<ScoreCategory> _mergedCategories() {
    if (categoriesLibrary case final l?) return l.categories;
    final out = <ScoreCategory>[];
    for (final l in _libraries) {
      for (final c in l.categories) {
        final i = out.indexWhere((x) => sameValue(x.name, c.name));
        if (i < 0) {
          out.add(c);
        } else {
          out[i] = out[i].copyWith(
            values: [
              ...out[i].values,
              for (final v in c.values)
                if (out[i].valueLike(v) == null) v,
            ],
          );
        }
      }
    }
    return List.unmodifiable(out);
  }

  /// [s]'s values in visible category [uid]: in All Libraries, also its
  /// values in every category named like it, one spelled differently in
  /// another library given once.
  List<String> categoryValuesOf(Score s, String uid) {
    if (categoriesLibrary != null || s.categories.isEmpty) {
      return s.valuesIn(uid);
    }
    final alike = _alikeUids(uid);
    if (alike == null) return s.valuesIn(uid);
    final seen = <String>{};
    return [
      for (final c in alike)
        for (final v in s.valuesIn(c))
          if (seen.add(foldValue(v))) v,
    ];
  }

  /// The uids of every category named like category [uid] (its own
  /// included), in library order; null when there's no such category.
  List<String>? _alikeUids(String uid) {
    _indexCategories();
    if (_ix.alike[uid] case final kept?) return kept;
    final name = _categoryByUid(uid)?.name;
    if (name == null) return null;
    return _ix.alike[uid] = [
      for (final l in _libraries)
        for (final c in l.categories)
          if (sameValue(c.name, name)) c.uid,
    ];
  }

  ScoreCategory? _categoryByUid(String uid) {
    _indexCategories();
    return _ix.catByUid[uid];
  }

  /// The scores (not items) in library [uid]: every one while there is
  /// only one library.
  Iterable<Score> scoresInLibrary(String uid) =>
      _allInLibrary(uid).where((s) => !s.isItem);

  /// [scoresInLibrary] with the items, which are in libraries of their own.
  Iterable<Score> _allInLibrary(String uid) =>
      _scores.where((s) => hasOneLibrary || s.libraries.contains(uid));

  /// Library [libraryUid]'s categories (none if there's no such library).
  List<ScoreCategory> categoriesOf(String libraryUid) =>
      libraryByUid(libraryUid)?.categories ?? const [];

  /// How many scores (items too) of library [libraryUid] have [value] in
  /// category [uid] (any value when [value] is null).
  int categoryCount(String libraryUid, String uid, [String? value]) =>
      _allInLibrary(libraryUid)
          .where(
            (s) => value == null
                ? s.valuesIn(uid).isNotEmpty
                : s.valuesIn(uid).any((v) => sameValue(v, value)),
          )
          .length;

  /// Adds a category called [name] to library [libraryUid], after the
  /// others, in the first color none there has yet.
  ScoreCategory? addCategory(String libraryUid, String name) {
    if (libraryByUid(libraryUid) == null) return null;
    final cats = categoriesOf(libraryUid);
    final used = {for (final c in cats) c.color % categoryColors.length};
    final free = [
      for (var i = 0; i < categoryColors.length; i++)
        if (!used.contains(i)) i,
    ];
    final c = ScoreCategory(
      uid: newUid(),
      name: name.trim(),
      color: free.isEmpty ? cats.length : free.first,
    );
    _putCategories(libraryUid, [...cats, c]);
    return c;
  }

  /// Renames or recolors category [uid] of library [libraryUid], or
  /// switches it to one value per score ([single]): a score with several
  /// then keeps the first.
  void editCategory(
    String libraryUid,
    String uid, {
    String? name,
    int? color,
    bool? single,
  }) => batch(() {
    final c = _cat(libraryUid, uid);
    if (c == null) return;
    if (single == true && !c.single) {
      _editScores(uid, (vs) => vs.take(1).toList());
    }
    _putCategory(
      libraryUid,
      c.copyWith(name: name?.trim(), color: color, single: single),
    );
  });

  /// Deletes category [uid] of library [libraryUid] and every score's
  /// values in it.
  void deleteCategory(String libraryUid, String uid) => batch(() {
    _editScores(uid, (_) => const []);
    _putCategories(libraryUid, [
      for (final c in categoriesOf(libraryUid))
        if (c.uid != uid) c,
    ]);
  });

  /// Moves library [libraryUid]'s category at [from] to [to] (indexes
  /// into the list without it).
  void moveCategory(String libraryUid, int from, int to) {
    final cats = [...categoriesOf(libraryUid)];
    if (from < 0 || from >= cats.length) return;
    final c = cats.removeAt(from);
    cats.insert(to.clamp(0, cats.length), c);
    _putCategories(libraryUid, cats);
  }

  /// Adds [value] to category [uid] of library [libraryUid], after the
  /// others. Returns the category's spelling of it (an existing one when
  /// it already has it), or null if there's no such category.
  String? addCategoryValue(String libraryUid, String uid, String value) {
    final c = _cat(libraryUid, uid);
    final v = value.trim();
    if (c == null || v.isEmpty) return null;
    if (c.valueLike(v) case final had?) return had;
    _putCategory(libraryUid, c.copyWith(values: [...c.values, v]));
    return v;
  }

  /// Renames [value] of category [uid] to [to], on every score that has
  /// it. A name the category already has merges the two
  /// ([mergeCategoryValue]).
  void renameCategoryValue(
    String libraryUid,
    String uid,
    String value,
    String to,
  ) {
    final c = _cat(libraryUid, uid);
    final name = to.trim();
    if (c == null || name.isEmpty || name == value) return;
    if (c.valueLike(name) case final other? when !sameValue(other, value)) {
      mergeCategoryValue(libraryUid, uid, value, other);
      return;
    }
    batch(() {
      _editScores(uid, (vs) => _replaced(vs, value, name));
      _putCategory(
        libraryUid,
        c.copyWith(values: [for (final v in c.values) v == value ? name : v]),
      );
    });
  }

  /// Takes [value] out of category [uid]: every score that has it gets
  /// [into] instead. Returns what puts the category's values and every
  /// score's values in it back as they were (for Undo).
  VoidCallback mergeCategoryValue(
    String libraryUid,
    String uid,
    String value,
    String into,
  ) {
    final c = _cat(libraryUid, uid);
    if (c == null || value == into) return () {};
    final undo = _categorySnapshot(libraryUid, uid);
    batch(() {
      _editScores(uid, (vs) => _replaced(vs, value, into));
      _putCategory(
        libraryUid,
        c.copyWith(values: [...c.values]..remove(value)),
      );
    });
    return undo;
  }

  /// What puts category [uid]'s values, and every score's values in it,
  /// back as they are now.
  VoidCallback _categorySnapshot(String libraryUid, String uid) {
    final values = [..._cat(libraryUid, uid)!.values];
    final had = {
      for (final s in _withTrashed)
        if (s.valuesIn(uid) case final vs when vs.isNotEmpty) s.id: [...vs],
    };
    return () => batch(() {
      final now = _cat(libraryUid, uid);
      if (now == null) return;
      final edited = [
        for (final s in _withTrashed)
          if (had[s.id] case final vs?)
            if (!_sameList(s.valuesIn(uid), vs)) s.withCategory(uid, vs),
      ];
      _putValues(edited);
      _putCategory(libraryUid, now.copyWith(values: values));
    });
  }

  /// Deletes [value] from category [uid] and from every score that has it.
  void deleteCategoryValue(String libraryUid, String uid, String value) =>
      batch(() {
        final c = _cat(libraryUid, uid);
        if (c == null) return;
        _editScores(
          uid,
          (vs) => [
            for (final v in vs)
              if (!sameValue(v, value)) v,
          ],
        );
        _putCategory(
          libraryUid,
          c.copyWith(values: [...c.values]..remove(value)),
        );
      });

  /// Moves category [uid]'s value at [from] to [to] (an index into the
  /// list without it).
  void moveCategoryValue(String libraryUid, String uid, int from, int to) {
    final c = _cat(libraryUid, uid);
    if (c == null || from < 0 || from >= c.values.length) return;
    final values = [...c.values];
    final v = values.removeAt(from);
    values.insert(to.clamp(0, values.length), v);
    _putCategory(libraryUid, c.copyWith(values: values));
  }

  ScoreCategory? _cat(String libraryUid, String uid) =>
      categoriesOf(libraryUid).where((c) => c.uid == uid).firstOrNull;

  /// [values] with [value] as [to] (once, if a score already had both).
  static List<String> _replaced(List<String> values, String value, String to) {
    final out = <String>[];
    for (final v in values) {
      final next = sameValue(v, value) ? to : v;
      if (!out.any((o) => sameValue(o, next))) out.add(next);
    }
    return out;
  }

  /// Gives every score with values in category [uid] what [change] makes
  /// of them: items, scores no longer in its library, and those in the
  /// Trash, too.
  void _editScores(
    String uid,
    List<String> Function(List<String> values) change,
  ) {
    final edited = [
      for (final s in _withTrashed)
        if (s.valuesIn(uid) case final vs when vs.isNotEmpty)
          if (change(vs) case final next when !_sameList(vs, next))
            s.withCategory(uid, next),
    ];
    _putValues(edited);
  }

  Iterable<Score> get _withTrashed =>
      _scores.followedBy([for (final t in _trash) t.score]);

  /// Puts the category values of [edited] in place, in the library and in
  /// the Trash.
  void _putValues(List<Score> edited) {
    if (edited.isEmpty) return;
    final byId = {for (final s in edited) s.id: s};
    for (final (i, t) in _trash.indexed.toList()) {
      final s = byId[t.score.id];
      if (s == null) continue;
      _trash[i] = _changes.trash[s.id] = (
        score: s,
        deletedAt: t.deletedAt,
        arrivedAt: t.arrivedAt,
      );
    }
    updateAll(edited);
  }

  void _putCategory(String libraryUid, ScoreCategory c) => _putCategories(
    libraryUid,
    [for (final x in categoriesOf(libraryUid)) x.uid == c.uid ? c : x],
  );

  void _putCategories(String libraryUid, List<ScoreCategory> cats) {
    if (libraryByUid(libraryUid) == null) return;
    _libraries = [
      for (final l in _libraries)
        l.uid == libraryUid
            ? l.copyWith(categories: cats, updatedAt: DateTime.now())
            : l,
    ];
    _changed();
  }
}
