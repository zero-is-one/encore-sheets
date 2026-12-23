part of 'applier.dart';

/// Scores that come back over the copy in this device's Trash.
extension on LocalApplier {
  /// What of [incoming] goes over [own], its copy in the Trash: not the
  /// parts changed later here. What's on the pages (markings, bookmarks,
  /// page turns) goes with the document, the later one.
  Future<Map<ScoreSection, SectionValue>> _newerThan(
    Score own,
    SideScore incoming,
  ) async {
    final mine = await SectionReader(
      const StorageDocs(),
      fingerprints.of,
      StampMapper(),
    ).read(own);
    const document = ScoreSection.document;
    bool later(ScoreSection s) => switch ((mine[s], incoming.sections[s])) {
      (final a?, final b?) => a.at.isAfter(b.at),
      _ => false,
    };
    // A piece shows its book's pages.
    final pages = _pagesTaken[incoming.parent];
    if (pages == null &&
        mine[document]?.key == incoming.sections[document]?.key) {
      return {
        for (final e in incoming.sections.entries)
          if (!later(e.key)) e.key: e.value,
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

  static bool _hasPdf(SectionValue? doc) =>
      FileRef.inData(doc?.data, 'pdf') != null;
}
