part of 'applier.dart';

/// Scores that come back over the copy in this device's Trash.
extension on LocalApplier {
  /// What of [incoming] goes over [own], its copy in the Trash: not the
  /// parts changed later here. What's on the pages (markings, bookmarks,
  /// page turns) goes with the document, the later one.
  Future<Map<ScoreSection, SectionValue>> _newerThan(
    Score own,
    SideScore incoming,
    SidePlan plan,
  ) async {
    final reader = SectionReader(
      const StorageDocs(),
      fingerprints.of,
      StampMapper(),
    );
    final mine = await reader.read(own);
    const document = ScoreSection.document;
    bool later(ScoreSection s) => switch ((mine[s], incoming.sections[s])) {
      (final a?, final b?) => a.at.isAfter(b.at),
      _ => false,
    };
    // A piece shows its book's pages.
    final pages = _pagesTaken[incoming.parent];
    if (pages == null &&
        mine[document]?.key == incoming.sections[document]?.key) {
      const ink = ScoreSection.annotations;
      return {
        for (final e in incoming.sections.entries)
          if (!later(e.key))
            e.key: e.key == ink
                ? _bothInks(own.uid, mine[ink], e.value, {
                    ...reader.sharedLayers.keys,
                    ...plan.layers.keys,
                  })
                : e.value,
      };
    }
    final here = own.isItem
        ? !(pages ?? !later(document))
        : _hasPdf(mine[document]) &&
              (later(document) || !_canShow(incoming.sections[document]));
    if (!own.isItem) _pagesTaken[own.uid] = !here;
    final out = <ScoreSection, SectionValue>{};
    for (final MapEntry(key: section, value: theirs)
        in incoming.sections.entries) {
      final (own, newest) = (mine[section], later(section));
      if (newest == here) {
        if (!here) out[section] = theirs;
        continue;
      }
      // The later one's, but for what's on the other's pages.
      final last = newest ? own! : theirs;
      final v = partOnPages(section, last, here ? own : theirs);
      if (v == null || identical(v, own)) continue;
      out[section] = identical(v, last) || identical(v, theirs)
          ? v
          : SectionValue(
              at: last.at.add(const Duration(milliseconds: 1)),
              data: v.data,
            );
    }
    return out;
  }

  /// What of [incoming] goes over [own], its copy in the Trash, when that
  /// keeps its pages: they changed since, and the ones [incoming] is for
  /// can't be had (the app's own snapshots hold no PDFs). What's on the
  /// pages stays with them then.
  Future<Map<ScoreSection, SectionValue>> _onPagesHere(
    Score own,
    SideScore incoming,
  ) async {
    const document = ScoreSection.document;
    final theirs = incoming.sections[document];
    final reader = SectionReader(
      const StorageDocs(),
      fingerprints.of,
      StampMapper(),
    );
    final mine = await reader.read(own);
    if (own.isItem) {
      // A piece shows its book's pages.
      if (_pagesTaken[incoming.parent] != false) return incoming.sections;
    } else {
      final here = mine[document];
      if (theirs == null || _canShow(theirs) || !_hasPdf(here)) {
        return incoming.sections;
      }
      // The same pages, only without their file.
      if (theirs.at == here!.at &&
          (theirs.data as Map?)?['pages'] == (here.data! as Map)['pages']) {
        return incoming.sections;
      }
      _pagesTaken[own.uid] = false;
    }
    return {
      for (final MapEntry(key: section, :value) in incoming.sections.entries)
        if (partOnPages(section, value, mine[section]) case final v?
            when !identical(v, mine[section]))
          section: v,
    };
  }

  /// The markings sent for score [uid] ([theirs]) with those only its copy
  /// here has ([mine]): what the other device made since the deletion it
  /// may have made without them. [shared]: the layers all scores share.
  SectionValue _bothInks(
    String uid,
    SectionValue? mine,
    SectionValue theirs,
    Set<String> shared,
  ) {
    if (mine == null || mine.isEmpty || sameInk(mine, theirs)) return theirs;
    final merged = InkMerge(
      uid: uid,
      here: (value: mine, name: DeviceName.current, shared: shared),
      there: (value: theirs, name: '', shared: shared),
      // The last sync that had both isn't remembered after a deletion.
      was: (_) => null,
      now: DateTime.now(),
    ).run();
    final both = SectionValue(
      at: theirs.at.add(const Duration(milliseconds: 1)),
      data: merged.data,
    );
    return sameInk(both, theirs) ? theirs : both;
  }

  /// Gives the scores in the Trash the uids the categories of library
  /// [group] take, where it has one of the same name instead of one here:
  /// they'd come back without their values.
  void _renameInTrash(Library lib, SideGroup group) {
    final had = lib.libraries.where((l) => l.uid == group.uid).firstOrNull;
    if (had == null || lib.trash.isEmpty) return;
    final now = categoriesFromJson(group.data['categories']);
    final kept = {for (final c in now) c.uid};
    final known = {for (final c in had.categories) c.uid};
    final to = <String, String>{};
    for (final c in had.categories) {
      if (kept.contains(c.uid)) continue;
      final same = now.where(
        (x) => !known.contains(x.uid) && sameValue(x.name, c.name),
      );
      if (same.length == 1) to[c.uid] = same.single.uid;
    }
    if (to.isEmpty) return;
    for (final t in lib.trash.toList()) {
      final s = t.score;
      if (!s.categories.keys.any(to.containsKey)) continue;
      lib.putInTrash(
        s.copyWith(
          categories: {
            for (final e in s.categories.entries) to[e.key] ?? e.key: e.value,
          },
        ),
      );
    }
  }

  static bool _hasPdf(SectionValue? doc) =>
      FileRef.inData(doc?.data, 'pdf') != null;
}
