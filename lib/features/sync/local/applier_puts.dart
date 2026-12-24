part of 'applier.dart';

/// A score's change waiting to be put in the library: [score] as sync makes
/// it from [was] (null: a new one), of which [sections] are sync's.
typedef _Put = ({Score? was, Score score, Set<ScoreSection> sections});

/// Scores sync puts in the library, kept here until [flush] so each put
/// doesn't copy the library. They're found by uid ([byUid]).
class _ScorePuts {
  _ScorePuts(this.lib);

  final Library lib;
  final _pending = <int, _Put>{};
  final _byUid = <String, Score>{};

  Score? byUid(String uid) => _byUid[uid] ?? lib.scoreByUid(uid);

  /// Puts in [s], made of [was] with [sections] changed.
  void put(
    Score s, {
    required Score? was,
    required Set<ScoreSection> sections,
  }) {
    final before = _pending[s.id];
    _pending[s.id] = (
      was: before == null ? was : before.was,
      score: s,
      sections: {...?before?.sections, ...sections},
    );
    _byUid[s.uid] = s;
  }

  /// Puts the scores waiting into the library, each over what it is by now;
  /// without the new ones if not [added].
  void flush({bool added = true}) {
    if (_pending.isEmpty) return;
    final puts = <Score>[];
    for (final MapEntry(key: id, value: p) in _pending.entries) {
      final (:was, :score, :sections) = p;
      final now = lib.tryById(id);
      if (was == null || now == null) {
        if (was == null && added) puts.add(score);
        continue;
      }
      final s = identical(now, was) ? score : _onto(now, score, sections);
      puts.add(s);
    }
    lib.putSyncedScores(puts);
    _pending.clear();
    _byUid.clear();
  }

  /// [now] with the [sections] sync changed in [s]. The rest may have
  /// changed since: the page it's open on isn't sync's.
  static Score _onto(Score now, Score s, Set<ScoreSection> sections) {
    var out = now;
    for (final section in sections) {
      out = switch (section) {
        ScoreSection.document => out.copyWith(
          pages: s.pages,
          parent: s.parent,
          from: s.from,
          to: s.to,
          file: s.file,
        ),
        ScoreSection.details => Score.fromJson({
          ...out.toJson()
            ..removeWhere((k, _) => scoreDetailsJson(now).containsKey(k)),
          ...scoreDetailsJson(s),
        }),
        ScoreSection.groups => out.copyWith(libraries: s.libraries),
        ScoreSection.annotations => out.copyWith(annotated: s.annotated),
        ScoreSection.display || ScoreSection.midi || ScoreSection.audio => out,
      };
    }
    return out.copyWith(
      edited: {
        ...now.edited,
        for (final section in sections) section: s.editedAt(section),
      },
    );
  }
}
