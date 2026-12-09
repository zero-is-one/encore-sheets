part of 'library.dart';

/// Tag groups: each library sorts the tags its scores use into named,
/// colored groups ([TagGroup]), such as Instrument or Occasion. Scores
/// don't change; Filters shows a section per group. The groups are part of
/// the library ([MusicLibrary.tagGroups]), so they sync with it, and each
/// change counts as an edit of it.
extension LibraryTagGroups on Library {
  /// The library whose tag groups the menus show and edit: the current
  /// one, or the only one. Null in All Libraries.
  MusicLibrary? get tagGroupsLibrary =>
      hasOneLibrary ? _libraries.first : currentLibrary;

  /// The tag groups the menus use: [tagGroupsLibrary]'s. In All Libraries,
  /// every library's, a group named like an earlier one merged into it.
  List<TagGroup> get visibleTagGroups {
    if (tagGroupsLibrary case final l?) return l.tagGroups;
    final out = <TagGroup>[];
    for (final l in _libraries) {
      for (final g in l.tagGroups) {
        final i = out.indexWhere((x) => sameValue(x.name, g.name));
        if (i < 0) {
          out.add(g);
        } else {
          out[i] = out[i].copyWith(
            tags: [
              ...out[i].tags,
              for (final t in g.tags)
                if (!out[i].has(t)) t,
            ],
          );
        }
      }
    }
    return out;
  }

  /// The visible group [tag] is in, if any.
  TagGroup? groupOfTag(String tag) =>
      visibleTagGroups.where((g) => g.has(tag)).firstOrNull;

  /// The scores (not items) in library [uid]: every one while there is
  /// only one library.
  Iterable<Score> scoresInLibrary(String uid) => _scores.where(
    (s) => !s.isItem && (hasOneLibrary || s.libraries.contains(uid)),
  );

  /// Library [libraryUid]'s groups (none if there's no such library).
  List<TagGroup> tagGroupsOf(String libraryUid) =>
      libraryByUid(libraryUid)?.tagGroups ?? const [];

  /// Adds a group called [name] to library [libraryUid], after the
  /// others, holding [tags] (taken out of any other group). Its color is
  /// [color], or the first one no group there has yet.
  TagGroup? addTagGroup(
    String libraryUid,
    String name, {
    int? color,
    List<String> tags = const [],
  }) {
    if (libraryByUid(libraryUid) == null) return null;
    var groups = tagGroupsOf(libraryUid);
    final used = {for (final g in groups) g.color % tagGroupColors.length};
    final free = [
      for (var i = 0; i < tagGroupColors.length; i++)
        if (!used.contains(i)) i,
    ];
    final g = TagGroup(
      uid: newUid(),
      name: name.trim(),
      color: color ?? (free.isEmpty ? groups.length : free.first),
    );
    groups = [...groups, g];
    for (final t in tags) {
      groups = _withTag(groups, t, g.uid);
    }
    _putTagGroups(libraryUid, groups);
    return groups.last;
  }

  /// Renames or recolors group [groupUid] of library [libraryUid].
  void editTagGroup(
    String libraryUid,
    String groupUid, {
    String? name,
    int? color,
  }) => _putTagGroups(libraryUid, [
    for (final g in tagGroupsOf(libraryUid))
      g.uid == groupUid ? g.copyWith(name: name?.trim(), color: color) : g,
  ]);

  /// Deletes group [groupUid] of library [libraryUid]. Its tags stay on
  /// the scores, in no group.
  void deleteTagGroup(String libraryUid, String groupUid) =>
      _putTagGroups(libraryUid, [
        for (final g in tagGroupsOf(libraryUid))
          if (g.uid != groupUid) g,
      ]);

  /// Puts [tag] in group [groupUid] of library [libraryUid], taking it out
  /// of any other there; null puts it in none.
  void moveTag(String libraryUid, String tag, String? groupUid) {
    final before = tagGroupsOf(libraryUid);
    final after = _withTag(before, tag, groupUid);
    final same = [for (final g in before) g.has(tag) ? g.uid : null]
        .nonNulls
        .firstOrNull;
    if (same == groupUid) return;
    _putTagGroups(libraryUid, after);
  }

  /// [groups] with [tag] in group [into] only (null: in none).
  static List<TagGroup> _withTag(
    List<TagGroup> groups,
    String tag,
    String? into,
  ) => [
    for (final g in groups)
      g.copyWith(
        tags: [
          for (final t in g.tags)
            if (!sameValue(t, tag)) t,
          if (g.uid == into) tag.trim(),
        ],
      ),
  ];

  void _putTagGroups(String libraryUid, List<TagGroup> groups) {
    if (libraryByUid(libraryUid) == null) return;
    _libraries = [
      for (final l in _libraries)
        l.uid == libraryUid
            ? l.copyWith(tagGroups: groups, updatedAt: DateTime.now())
            : l,
    ];
    _changed();
  }
}
