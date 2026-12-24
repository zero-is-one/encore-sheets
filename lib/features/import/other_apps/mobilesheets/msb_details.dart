import '../../../../core/library/library.dart';
import '../../../../core/models/score.dart';
import '../../../../core/models/setlist.dart';
import '../other_app.dart';
import 'msb_model.dart';

/// Puts a song's details and groupings on the score it became, and the
/// backup's setlists and collections into the library.
class MsDetails {
  MsDetails(this.library, this.choices)
    : home = (library.categoriesLibrary ?? library.libraries.first).uid;

  final Library library;
  final OtherAppChoices choices;

  /// The library the categories go in.
  final String home;
  final _categories = <String, String>{};

  /// [score] with [song]'s title, rating, difficulty, length and, when
  /// chosen, its composers, genres, key, keywords and other groupings.
  ///
  /// [existing]: the score was already in the library. Its title, rating,
  /// difficulty and length stay as they are, and a composer, genre or key
  /// is only filled in where it has none; tags and category values are
  /// added to its own.
  Score apply(Score score, MsSong song, {bool existing = false}) {
    var s = existing
        ? score
        : score.copyWith(
            title: song.title.isEmpty ? null : song.title,
            rating: song.stars,
            difficulty: song.difficulty,
            seconds: song.duration > 0 ? song.duration : null,
          );
    if (!choices.has(OtherAppPart.categories)) return s;
    final keywords = [
      for (final k in song.keywords.split(','))
        if (k.trim().isNotEmpty) k.trim(),
    ];
    String? fill(String had, List<String> values) =>
        values.isEmpty || (existing && had.trim().isNotEmpty)
        ? null
        : values.join(', ');
    s = s.copyWith(
      composer: fill(s.composer, song.values(MsField.composer)),
      era: fill(s.era, song.values(MsField.genre)),
      keySignature: fill(s.keySignature, [
        ...song.values(MsField.key).take(1),
      ]),
      tags: {...s.tags, ...keywords}.toList(),
    );
    final named = {
      MsField.artist: choices.names.artist,
      MsField.book: choices.names.book,
      MsField.year: choices.names.year,
      MsField.sourceType: choices.names.sourceType,
      MsField.customGroup: choices.names.customGroup,
      MsField.label: choices.names.label,
    };
    for (final MapEntry(key: field, value: name) in named.entries) {
      final values = song.values(field);
      if (values.isEmpty) continue;
      s = _withValues(s, name, values);
    }
    return s;
  }

  /// [s] with [values] added in the category called [name] (made if the
  /// library has none by that name).
  Score _withValues(Score s, String name, List<String> values) {
    final uid = _categories[name.toLowerCase()] ??= _category(name);
    // Of a category with one value for each score, the one it has stays.
    final single = library
        .categoriesOf(home)
        .any((c) => c.uid == uid && c.single);
    if (single && s.valuesIn(uid).isNotEmpty) return s;
    final spelled = [
      for (final v in single ? values.take(1) : values)
        ?library.addCategoryValue(home, uid, v),
    ];
    final into = library.hasOneLibrary || s.libraries.contains(home)
        ? s
        : s.copyWith(libraries: [...s.libraries, home]);
    return into.withCategory(uid, {...s.valuesIn(uid), ...spelled}.toList());
  }

  String _category(String name) {
    for (final c in library.categoriesOf(home)) {
      if (c.name.toLowerCase() == name.toLowerCase()) return c.uid;
    }
    return library.addCategory(home, name)!.uid;
  }

  /// Adds the groups of [ms] to the library as setlists and collections, as
  /// chosen, with [scores] (song id → score id), and notes in [result] how
  /// many setlists were made. An import that was stopped makes none: they'd
  /// miss the songs it didn't get to, and importing again would make the
  /// whole ones beside them.
  void addGroups(MsLibrary ms, Map<int, int> scores, OtherAppResult result) {
    final wanted = choices.has(OtherAppPart.setlists);
    if (wanted && result.cancelled) {
      result.note(OtherAppNote.setlistsLater, ms.setlists.length);
    } else if (wanted) {
      for (final g in ms.setlists) {
        final ids = [for (final id in g.songIds) ?scores[id]];
        if (ids.isEmpty) continue;
        library.saveSetlist(
          Setlist(id: 'new', name: g.name, meta: '', scoreIds: ids),
        );
        result.setlists++;
      }
    }
    final as = choices.collectionsAs;
    if (as == null) return;
    final collections = [
      for (final g in ms.collections)
        if (g.name.isNotEmpty)
          (g.name, {for (final id in g.songIds) ?scores[id]}),
    ];
    switch (as) {
      case CollectionsAs.tags:
        final tags = <int, Set<String>>{};
        for (final (name, ids) in collections) {
          for (final id in ids) {
            tags.putIfAbsent(id, () => {}).add(name);
          }
        }
        library.updateAll([
          for (final MapEntry(key: id, value: add) in tags.entries)
            if (library.tryById(id) case final s?)
              s.copyWith(tags: {...s.tags, ...add}.toList()),
        ]);
      case CollectionsAs.category:
        final changed = <int, Score>{};
        for (final (name, ids) in collections) {
          for (final id in ids) {
            final s = changed[id] ?? library.tryById(id);
            if (s == null) continue;
            changed[id] = _withValues(s, choices.names.collection, [name]);
          }
        }
        library.updateAll(changed.values);
      case CollectionsAs.libraries:
        final was = library.current;
        for (final (name, ids) in collections) {
          final existing = library.libraries
              .where((l) => l.name.toLowerCase() == name.toLowerCase())
              .firstOrNull;
          final uid = (existing ?? library.addLibrary(name)).uid;
          library.setScoresInLibrary(ids, uid, on: true);
        }
        // Making a library switches to it: go back to where the user was.
        library.switchLibrary(was);
    }
  }
}
