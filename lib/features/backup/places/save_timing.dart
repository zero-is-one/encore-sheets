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
    _last = DateTime.now();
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
      _tried[id] = (at: DateTime.now(), sent: sent);

  void forget(String id) => _tried.remove(id);

  Duration _gap(BackupPlace p, int sent) {
    if (p.problem != null) return _afterProblem;
    if (p.kind != PlaceKind.cloud) return _gapHere;
    // A minute more for every 2 MB.
    final more = _gapCloud + Duration(minutes: sent ~/ (2 * 1024 * 1024));
    return more > _gapMost ? _gapMost : more;
  }

  /// Whether the changes should go to [p] now. [away]: the app is being
  /// put away. [retry]: what kept it from being reached may have passed.
  bool due(BackupPlace p, {bool away = false, bool retry = false}) {
    final now = DateTime.now();
    if (_tried[p.id] case (:final at, :final sent)) {
      final since = now.difference(at);
      if (away) return since > const Duration(minutes: 1);
      if (retry && p.problem != null) {
        return since > const Duration(seconds: 30);
      }
      if (since < _gap(p, sent)) return false;
    }
    if (away || retry) return true;
    final last = _last;
    if (last == null || now.difference(last) >= _quiet) return true;
    final first = _first;
    return first != null && now.difference(first) >= _longest;
  }
}
