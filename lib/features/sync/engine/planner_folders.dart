part of 'planner.dart';

/// Settling how a library's setlists are arranged in folders.
extension on Planner {
  /// The setlist folders library [ga] here and [gb] there get, for each side
  /// that hasn't got them (null: none). Folders made, moved and deleted on
  /// two devices since the last sync are all kept so; what both changed, or
  /// when it isn't known what they had, goes by who arranged them last.
  Map<SyncSide, Object?> _folders(SideGroup ga, SideGroup gb) {
    final (fa, fb) = (ga.data[libraryFoldersKey], gb.data[libraryFoldersKey]);
    final (ka, kb) = (foldersKeyOf(fa), foldersKeyOf(fb));
    if (ka == kb) return const {};
    if (options.rule == MergeRule.alwaysThis) return {SyncSide.there: fa};
    if (options.rule == MergeRule.alwaysOther) return {SyncSide.here: fb};
    final group = SyncMemory.foldersPart(ga.uid);
    final whole = memory?.groups[group];
    SyncSide newer() {
      if (options.rule == MergeRule.newest) {
        plan.byClock.add((lane: Lane.groups, uid: ga.uid));
      }
      return _newerFolders(fa, fb);
    }

    if (Planner._onlyChanged(whole, ka, kb) ??
            (whole == null || !_piecewise ? newer() : null)
        case final from?) {
      final (to, wins, loses) = from == SyncSide.here
          ? (SyncSide.there, fa, fb)
          : (SyncSide.here, fb, fa);
      // Also with a clock that's behind.
      final late = !_arrangedAt(wins).isAfter(_arrangedAt(loses));
      return {
        to: late ? _arranged(wins, _after(_arrangedAt(loses), null)) : wins,
      };
    }
    final (pa, pb) = (folderPieces(fa), folderPieces(fb));
    final was = partsWere(memory?.groups, group, whole, (ka, pa), (kb, pb));
    final kept = <String>{};
    final places = <String, Object?>{};
    for (final name in {...pa.keys, ...pb.keys}) {
      final from = pa[name] == pb[name]
          ? SyncSide.here
          : Planner._pieceFrom(name, was, pa, pb) ?? newer();
      if (!(from == SyncSide.here ? pa : pb).containsKey(name)) continue;
      final key = name.substring(folderPiece.length);
      if (name.startsWith(folderPiece)) {
        kept.add(key);
      } else {
        final f = (from == SyncSide.here ? fa : fb)! as Map;
        places[key] = (f['places'] as Map)[key];
      }
    }
    final merged = _arranged({
      'kept': kept.toList()..sort(),
      'places': places,
    }, _after(_arrangedAt(fa), _arrangedAt(fb)));
    final key = foldersKeyOf(merged);
    return {
      if (ka != key) SyncSide.here: merged,
      if (kb != key) SyncSide.there: merged,
    };
  }

  static DateTime _arrangedAt(Object? f) =>
      DateTime.tryParse(f is Map ? f['at'] as String? ?? '' : '')?.toUtc() ??
      DateTime.utc(1970);

  static Object _arranged(Object? f, DateTime at) => {
    if (f is Map) ...f,
    'at': at.toIso8601String(),
  };

  /// Whose setlist folders were arranged last; alike, the larger content,
  /// so both sides pick the same.
  SyncSide _newerFolders(Object? here, Object? there) {
    final order = _arrangedAt(here).compareTo(_arrangedAt(there));
    if (order != 0) return order > 0 ? SyncSide.here : SyncSide.there;
    return contentKey(here).compareTo(contentKey(there)) >= 0
        ? SyncSide.here
        : SyncSide.there;
  }
}
