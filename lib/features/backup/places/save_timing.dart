import 'package:clock/clock.dart';

import 'backup_place.dart';

/// When a change is saved to each place: a moment after the last one, not
/// at every stroke of the pen, and not again until some time has passed.
/// The library goes up whole each time, packed, so a cloud place waits
/// longer the bigger that is.
class SaveTiming {
  /// How long nothing must change first, and how long that may put off a
  /// save while things keep changing.
  static const _quiet = Duration(seconds: 15);
  static const _longest = Duration(minutes: 5);

  static const _gapHere = Duration(minutes: 2);
  static const _gapCloud = Duration(minutes: 5);
  static const _gapMost = Duration(minutes: 30);

  /// How long until a place with a problem is tried again by itself.
  static const _afterProblem = Duration(minutes: 30);

  int _seen = 0;
  DateTime? _first;
  DateTime? _last;
  final _tried = <String, ({DateTime at, int sent})>{};

  /// The places to try again as soon as may be ([ask]).
  final _asked = <String>{};

  /// Notes the library's [revision]: whether something changed since the
  /// last look.
  bool look(int revision) {
    if (revision == _seen) return false;
    _seen = revision;
    touched();
    return true;
  }

  /// Something changed just now.
  void touched() {
    _last = clock.now();
    _first ??= _last;
  }

  /// A save read the library at [revision]: what was written to do so
  /// isn't a change.
  void read(int revision) {
    if (revision > _seen) _seen = revision;
    _first = null;
  }

  /// A save to the place [id] was tried, and put in [sent] bytes.
  void tried(String id, {int sent = 0}) =>
      _tried[id] = (at: clock.now(), sent: sent);

  /// What kept the place [id] from being reached may have passed: it's tried
  /// again once it may be, however soon after the last time that was.
  void ask(String id) => _asked.add(id);

  /// A save to the place [id] begins: what was asked before it is done.
  void began(String id) => _asked.remove(id);

  void forget(String id) {
    _tried.remove(id);
    _asked.remove(id);
  }

  Duration _gap(BackupPlace p, int sent) {
    if (p.problem != null) return _afterProblem;
    if (p.kind != PlaceKind.cloud) return _gapHere;
    // A minute more for every 2 MB.
    final more = _gapCloud + Duration(minutes: sent ~/ (2 * 1024 * 1024));
    return more > _gapMost ? _gapMost : more;
  }

  /// How long ago [at] was, also after the clock was set back: a save must
  /// not wait until it's caught up.
  static Duration _since(DateTime at, DateTime now) =>
      now.isBefore(at) ? _gapMost : now.difference(at);

  /// Whether the changes should go to [p] now. [away]: the app is being
  /// put away. [retry]: what kept it from being reached may have passed.
  bool due(BackupPlace p, {bool away = false, bool retry = false}) {
    final now = clock.now();
    if (_tried[p.id] case (:final at, :final sent)) {
      final since = _since(at, now);
      if (away) return since > const Duration(minutes: 1);
      if (p.problem != null && (retry || _asked.contains(p.id))) {
        return since > const Duration(seconds: 30);
      }
      if (since < _gap(p, sent)) return false;
    }
    if (away || retry) return true;
    final last = _last;
    if (last == null || _since(last, now) >= _quiet) return true;
    final first = _first;
    return first != null && _since(first, now) >= _longest;
  }
}
