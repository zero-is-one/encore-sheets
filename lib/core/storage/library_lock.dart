import 'dart:async';

/// What changes the library on disk as a whole takes its turn here: putting
/// another library in place (a restore, a recovery) and making a sync's
/// changes. A sync stopped by the user still finishes the changes it's
/// making; a library put in place meanwhile would get them under its own
/// scores' ids. So would a file on its way into the library folder, which
/// takes a turn too (`LibraryImport.writeFile`).
abstract final class LibraryLock {
  /// The last turn taken, until it ends.
  static Future<void>? _last;

  /// The turn a zone is part of. A timer or other work started in one may
  /// go on after it: by then it's over, and that work waits as any other.
  static final _turn = Object();

  /// Runs [work] once no other is running. Inside another's [work] it's
  /// part of that one.
  static Future<T> run<T>(Future<T> Function() work) async {
    if (Zone.current[_turn] case final Completer<void> turn
        when !turn.isCompleted) {
      return work();
    }
    final before = _last;
    final done = Completer<void>();
    _last = done.future;
    if (before != null) await before;
    try {
      return await runZoned(work, zoneValues: {_turn: done});
    } finally {
      if (identical(_last, done.future)) _last = null;
      done.complete();
    }
  }
}
