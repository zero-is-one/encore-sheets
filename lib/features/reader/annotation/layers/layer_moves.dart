import '../annotation_session.dart';
import '../ink/ink_model.dart';
import 'score_layers.dart';

/// What a change to the layers did: the [layer] as it is now, how many
/// other scores got a copy of their own, and how to take it back.
typedef LayerChange = ({
  AnnotationLayer layer,
  int copies,
  void Function() undo,
});

/// Changes to the Layers list of a score. Each saves the scores it
/// touches; saving the preferences (the shared layers) is the caller's.
extension LayerMoves on ScoreInk {
  bool owns(AnnotationLayer l) => ownLayers.contains(l);

  /// Adds a new layer on top of its group (this score's [own], or the
  /// shared ones) and makes it the active one.
  AnnotationLayer addLayer({required bool own}) {
    // A saved, user-renamable name: kept in English.
    final l = AnnotationLayer('Layer ${layers.length + 1}');
    if (own) {
      addOwnLayer(l);
      saveLayers();
    } else {
      SharedLayers.addNew(l);
    }
    SharedLayers.chosen = l.id;
    return l;
  }

  /// A copy of [l], with its ink on this score, under it in its group.
  void duplicateLayer(AnnotationLayer l) {
    // A saved, user-renamable name: kept in English.
    final copy = AnnotationLayer('${l.name} copy');
    if (owns(l)) {
      addOwnLayer(copy, at: ownLayers.indexOf(l) + 1);
      saveLayers();
    } else {
      SharedLayers.addNew(copy, at: SharedLayers.all.indexOf(l) + 1);
    }
    copyLayer(l.id, copy.id);
  }

  /// Removes [l]: from this score if it's its own, else from every score.
  /// Its ink stays on the pages, unseen, for the undo it returns. A
  /// score's last layer stays (null).
  void Function()? deleteLayer(AnnotationLayer l) {
    if (layers.length < 2) return null;
    final own = owns(l);
    final group = own ? ownLayers : SharedLayers.all;
    final at = group.indexOf(l);
    final wasActive = activeLayer == l;
    group.remove(l);
    if (own) {
      saveLayers();
    } else {
      SharedLayers.deleted.add(l.id);
    }
    if (wasActive) SharedLayers.chosen = activeLayer.id;
    return () {
      final ink = ScoreInk.of(id);
      if (own) {
        if (ink.layerById(l.id) != null) return;
        ink
          ..addOwnLayer(l, at: at)
          ..saveLayers();
      } else {
        SharedLayers.deleted.remove(l.id);
        if (SharedLayers.byId(l.id) != null) return;
        SharedLayers.all.insert(at.clamp(0, SharedLayers.all.length), l);
      }
      if (wasActive) SharedLayers.chosen = l.id;
    };
  }

  /// Puts [l] in this score's [own] layers or the shared ones, at [at] from
  /// the top of that group (counted without [l]).
  ///
  /// A layer that becomes shared keeps its id, so its ink stays where it
  /// is. One that becomes this score's own leaves every other score, so
  /// each with ink on it gets a copy of its own; they all get new ids, as
  /// another device may still have the shared layer.
  LayerChange placeLayer(
    AnnotationLayer l, {
    required bool own,
    required int at,
  }) {
    if (owns(l) == own) return own ? _reorderOwn(l, at) : _reorderShared(l, at);
    _finishTyping(l);
    return own ? _makeOwn(l, at) : _makeShared(l, at);
  }

  /// Ends the notes being typed on any score with ink on [l]: moving it
  /// makes that ink anew, and an open note would no longer find its own.
  void _finishTyping(AnnotationLayer l) =>
      AnnotationSession.finishTyping({id, ...ScoreInk.mayUse(l.id)});

  LayerChange _reorderOwn(AnnotationLayer l, int at) {
    final was = ownLayers.indexOf(l);
    ownLayers.remove(l);
    addOwnLayer(l, at: at);
    saveLayers();
    return (
      layer: l,
      copies: 0,
      undo: () {
        final ink = ScoreInk.of(id);
        final now = ink.ownLayers.where((x) => x.id == l.id).firstOrNull;
        if (now == null) return;
        ink.ownLayers.remove(now);
        ink
          ..addOwnLayer(now, at: was)
          ..saveLayers();
      },
    );
  }

  LayerChange _reorderShared(AnnotationLayer l, int at) {
    final all = SharedLayers.all;
    final was = all.indexOf(l);
    all.remove(l);
    final blended = _insertShared(l, at);
    return (
      layer: l,
      copies: 0,
      undo: () {
        if (!all.remove(l)) return;
        all.insert(was.clamp(0, all.length), l);
        _blend(blended);
      },
    );
  }

  /// Puts [l] among the shared layers where the user said, which gives it
  /// (and blended layers it parts from those under it) a drawing order of
  /// its own. Returns the layers that were blended until now.
  List<AnnotationLayer> _insertShared(AnnotationLayer l, int at) {
    final all = SharedLayers.all;
    final i = at.clamp(0, all.length);
    final were = [if (l.blended) l];
    if (i < all.length && all[i].blended) {
      for (var n = i - 1; n >= 0 && all[n].blended; n--) {
        were.add(all[n]);
      }
    }
    for (final x in were) {
      x.blended = false;
    }
    all.insert(i, l);
    return were;
  }

  void _blend(List<AnnotationLayer> layers) {
    for (final l in layers) {
      l.blended = true;
    }
  }

  LayerChange _makeShared(AnnotationLayer l, int at) {
    final was = ownLayers.indexOf(l);
    ownLayers.remove(l);
    final blended = _insertShared(l, at);
    saveLayers();
    return (
      layer: l,
      copies: 0,
      undo: () {
        if (!SharedLayers.all.contains(l)) return;
        _finishTyping(l);
        SharedLayers.all.remove(l);
        _blend(blended);
        // Drawn on in another score meanwhile: that ink keeps a layer too.
        _handOut(l, except: id);
        ScoreInk.of(id)
          ..addOwnLayer(l, at: was)
          ..saveLayers();
      },
    );
  }

  LayerChange _makeOwn(AnnotationLayer l, int at) {
    final was = SharedLayers.all.indexOf(l);
    SharedLayers.all.remove(l);
    final copies = _handOut(l, except: id);
    final mine = l.copy();
    relabel({l.id: mine.id});
    addOwnLayer(mine, at: at);
    saveLayers();
    if (SharedLayers.chosen == l.id) SharedLayers.chosen = mine.id;
    return (
      layer: mine,
      copies: copies.length,
      undo: () {
        if (SharedLayers.byId(l.id) != null) return;
        AnnotationSession.finishTyping({id, ...copies.keys});
        // Renamed or hidden since: it stays so.
        l
          ..name = mine.name
          ..visible = mine.visible;
        SharedLayers.all.insert(was.clamp(0, SharedLayers.all.length), l);
        for (final MapEntry(key: score, value: copy) in {
          ...copies,
          id: mine.id,
        }.entries) {
          ScoreInk.of(score)
            ..ownLayers.removeWhere((x) => x.id == copy)
            ..relabel({copy: l.id})
            ..saveLayers();
        }
        if (SharedLayers.chosen == mine.id) SharedLayers.chosen = l.id;
      },
    );
  }

  /// Gives every score but [except] with ink on [l] a copy of the layer,
  /// with that ink on it: under its other own layers, nearest to where the
  /// shared layer was. Returns the copies' ids by score.
  Map<int, int> _handOut(AnnotationLayer l, {required int except}) {
    final copies = <int, int>{};
    for (final score in ScoreInk.mayUse(l.id)) {
      if (score == except) continue;
      final ink = ScoreInk.of(score);
      if (!ink.usesLayer(l.id, undone: true)) continue;
      final copy = l.copy();
      ink
        ..relabel({l.id: copy.id})
        ..addOwnLayer(copy, at: ink.ownLayers.length)
        ..saveLayers();
      copies[score] = copy.id;
    }
    return copies;
  }
}
