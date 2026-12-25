import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/device_id.dart';
import 'backup_folder.dart';
import 'backup_places.dart';
import 'checkpoints.dart';

/// Which part of the list a copy is in.
enum CopyKind {
  /// The one that's always current.
  latest,

  /// The user asked for it.
  kept,

  /// One from before.
  checkpoint,
}

/// A copy in one place.
typedef CopyAt = ({BackupPlace place, BackupCopy copy});

/// The same copy of a library wherever it is: one row of the list.
class CopyGroup {
  const CopyGroup(this.kind, this.at);

  final CopyKind kind;

  /// The newest first; never empty.
  final List<CopyAt> at;

  BackupCopy get copy => at.first.copy;

  bool get ofThisDevice => copy.deviceId == DeviceId.current;

  /// The one to take it from unless told otherwise: on this device there's
  /// nothing to download.
  CopyAt get nearest =>
      at.where((a) => !a.place.away).firstOrNull ??
      at.where((a) => a.place.kind == PlaceKind.folder).firstOrNull ??
      at.first;
}

/// [found] (each place's copies) as one list: every device's latest, the
/// copies the user kept, and the checkpoints, each newest first. Places are saved
/// to one after the other, so their copies of one day are the same copy; ones the
/// user kept are the same when they were asked for together. The ones in a
/// manual place are backups of their own, also several on one day. A copy
/// dated later than now, made while the clock was ahead, is no device's
/// latest, unless there's no other.
List<CopyGroup> groupCopies(Map<BackupPlace, List<BackupCopy>> found) {
  final at = DateTime.now();
  bool ahead(BackupCopy c) => c.made.isAfter(at);
  final latest = <String, BackupCopy>{};
  for (final copies in found.values) {
    for (final c in copies) {
      if (c.kept) continue;
      final now = latest[c.deviceId];
      if (now == null ||
          (ahead(c) == ahead(now) ? c.made.isAfter(now.made) : ahead(now))) {
        latest[c.deviceId] = c;
      }
    }
  }
  final groups = <(CopyKind, String, Object), List<List<CopyAt>>>{};
  for (final MapEntry(key: place, value: copies) in found.entries) {
    final newest = <String>{};
    for (final c in [...copies]..sort((a, b) => b.made.compareTo(a.made))) {
      final CopyKind kind;
      final Object day;
      if (c.kept) {
        (kind, day) = (CopyKind.kept, c.made.millisecondsSinceEpoch);
      } else {
        // A place that fell behind has an older one: that's no latest.
        final newestOf = latest[c.deviceId]!;
        final last = newestOf.made;
        final byHand = place.manual && c.deviceId == DeviceId.current;
        final current =
            ahead(c) == ahead(newestOf) &&
            newest.add(c.deviceId) &&
            _day(c.made) == _day(last) &&
            // One made by hand may lack most of the day.
            (!byHand || !place.changed || c.made == last);
        (kind, day) = current
            ? (CopyKind.latest, 0)
            : (
                CopyKind.checkpoint,
                byHand ? c.made.millisecondsSinceEpoch : _day(c.made),
              );
      }
      final here = (place: place, copy: c);
      final same = groups[(kind, c.deviceId, day)] ??= [];
      // A place's next copy of that day is another one (the one from before
      // a restore, say): it goes with the nearest in time elsewhere.
      Duration apart(List<CopyAt> g) =>
          g.first.copy.made.difference(c.made).abs();
      final free = [
        for (final g in same)
          if (!g.any((a) => identical(a.place, place))) g,
      ]..sort((a, b) => apart(a).compareTo(apart(b)));
      if (free.isEmpty) {
        same.add([here]);
      } else {
        free.first.add(here);
      }
    }
  }
  return [
    for (final MapEntry(key: (kind, _, _), value: same) in groups.entries)
      for (final at in same)
        CopyGroup(kind, at..sort((a, b) => b.copy.made.compareTo(a.copy.made))),
  ]..sort((a, b) {
    if (a.kind != b.kind) return a.kind.index - b.kind.index;
    // This device's latest before the others'.
    if (a.kind == CopyKind.latest && a.ofThisDevice != b.ofThisDevice) {
      return a.ofThisDevice ? -1 : 1;
    }
    return b.copy.made.compareTo(a.copy.made);
  });
}

int _day(DateTime t) => CheckpointEvery.day.periodOf(t);

/// Reads what each place holds, for the lists of backups, and again when
/// something was saved there.
class CopyFinder extends ChangeNotifier {
  CopyFinder(this._places) {
    _places.addListener(_check);
  }

  final BackupPlaces _places;

  final _found = <String, List<BackupCopy>>{};
  final _failed = <String>{};

  /// Where each place was, and when it was last saved to, when looked in.
  final _looked = <String, (BackupWhere, DateTime?)>{};
  bool _looking = false;
  bool _again = false;
  bool _gone = false;

  bool get looking => _looking;

  /// The places that couldn't be read.
  List<BackupPlace> get failed => [
    for (final p in _places.places)
      if (_failed.contains(p.id)) p,
  ];

  /// Whether the place [id] couldn't be read the last time.
  bool unread(String id) => _failed.contains(id);

  /// Whether the place [id] is being read for the first time.
  bool waiting(String id) =>
      _looked.containsKey(id) && !_found.containsKey(id) && !unread(id);

  Map<BackupPlace, List<BackupCopy>> get found => {
    for (final p in _places.places) p: ?_found[p.id],
  };

  List<BackupCopy> of(String id) => _found[id] ?? const [];

  /// Looks in every place; what was found before shows meanwhile. Asked
  /// for while it looks, it looks once more: a copy may just be deleted.
  Future<void> look() async {
    _again = true;
    if (_looking) return;
    _looking = true;
    _tell();
    while (_again && !_gone) {
      _again = false;
      await Future.wait([for (final p in _places.places) lookIn(p)]);
    }
    _looking = false;
    _tell();
    // Saved to meanwhile.
    if (!_gone) _check();
  }

  void _check() {
    if (_looking) return;
    for (final p in _places.places) {
      if (_looked.containsKey(p.id) && _looked[p.id] == (p.where, p.last)) {
        continue;
      }
      // A new place has nothing until its first backup is done.
      if (p.last == null && !_looked.containsKey(p.id)) continue;
      unawaited(lookIn(p));
    }
  }

  /// Looks in [p] alone.
  @visibleForTesting
  Future<void> lookIn(BackupPlace p) async {
    if (_looked[p.id]?.$1 != p.where) {
      _found.remove(p.id);
      _failed.remove(p.id);
    }
    final look = _looked[p.id] = (p.where, p.last);
    try {
      final folder = await _places.openFolder(look.$1);
      final copies = await folder.list();
      // Looked in again meanwhile, perhaps with another account.
      if (_looked[p.id] != look) return;
      _found[p.id] = copies;
      _failed.remove(p.id);
    } on Object catch (e) {
      if (_looked[p.id] != look) return;
      debugPrint('Could not list backups: $e');
      _failed.add(p.id);
    }
    _tell();
  }

  void _tell() {
    if (!_gone) notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _places.removeListener(_check);
    super.dispose();
  }
}
