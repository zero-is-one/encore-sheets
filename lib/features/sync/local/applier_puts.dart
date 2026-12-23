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
        // One erased meanwhile stays so.
        if (was == null && added) puts.add(score);
        continue;
      }
      final s = identical(now, was) ? score : _onto(now, was, score, sections);
      if (lib.isTrashed(id) && !_wasTrashed.contains(id)) {
        lib.putInTrash(s);
      } else {
        puts.add(s);
      }
    }
    lib.putSyncedScores(puts);
    _pending.clear();
    _byUid.clear();
    _wasTrashed.clear();
  }

  /// The scores waiting that come back from the Trash.
  final _wasTrashed = <int>{};

  /// Score [id] is to come out of the Trash.
  void back(int id) => _wasTrashed.add(id);

  /// [now], changed since it was [was], with the [sections] sync changed in
  /// [s]; of its details, what was edited meanwhile stays.
  static Score _onto(
    Score now,
    Score was,
    Score s,
    Set<ScoreSection> sections,
  ) {
    var out = now;
    final dates = {...now.edited};
    for (final section in sections) {
      final edited = now.edited[section] != was.edited[section];
      switch (section) {
        case ScoreSection.document:
          out = out.copyWith(
            pages: s.pages,
            parent: s.parent,
            from: s.from,
            to: s.to,
            file: s.file,
          );
        case ScoreSection.details:
          final (a, b, c) = (
            scoreDetailsJson(was),
            scoreDetailsJson(now),
            scoreDetailsJson(s),
          );
          bool mine(String k) => contentKey(a[k]) != contentKey(b[k]);
          final json = {...out.toJson()}
            ..removeWhere((k, _) => b.containsKey(k));
          out = Score.fromJson({
            ...json,
            for (final k in {...b.keys, ...c.keys}) k: ?(mine(k) ? b : c)[k],
          });
        case ScoreSection.groups:
          if (!edited) out = out.copyWith(libraries: s.libraries);
        case ScoreSection.annotations:
          if (!edited) out = out.copyWith(annotated: s.annotated);
        case ScoreSection.display || ScoreSection.midi || ScoreSection.audio:
          break;
      }
      // Edited after sync wrote it: that's the later.
      if (!edited || section == ScoreSection.document) {
        dates[section] = s.editedAt(section);
      }
    }
    return out.copyWith(edited: dates);
  }
}
