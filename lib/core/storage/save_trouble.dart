import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../error_log.dart';
import 'disk_space.dart';
import 'save_reserve.dart';

/// Why changes aren't saved.
enum SaveCause {
  /// The device's storage is full.
  full,
  other,
}

typedef _Failing = ({SaveCause cause, Future<void> Function() retry});

/// The changes that couldn't be saved, whatever they're in: documents
/// and ink (`AppStorage`), the library (`LibraryStore`), small settings
/// files ([saveJsonFile]). Each saver reports here and keeps its newest
/// version; this tries them again every few seconds until they're saved,
/// and tells the app to say so meanwhile.
class SaveTrouble extends ChangeNotifier {
  SaveTrouble._();

  static final shared = SaveTrouble._();

  /// How long between tries.
  @visibleForTesting
  static Duration retryEvery = const Duration(seconds: 4);

  /// How long between looks at whether there's room again ([low]).
  @visibleForTesting
  static Duration lookEvery = const Duration(seconds: 20);

  final _failing = <Object, _Failing>{};

  /// From the first failure until all is well again: logged once.
  bool _open = false;
  bool _low = false;
  Timer? _timer;
  Timer? _look;
  Future<void>? _retrying;

  /// Some changes aren't saved.
  bool get unsaved => _failing.isNotEmpty;

  /// All is saved, but the device is still full: the next save may fail.
  bool get low => _low && !unsaved;

  /// Saving has failed, and the trouble isn't over.
  bool get active => unsaved || _low;

  SaveCause get cause =>
      _low || _failing.values.any((f) => f.cause == SaveCause.full)
      ? SaveCause.full
      : SaveCause.other;

  /// Whether what [what] saves isn't saved.
  bool holds(Object what) => _failing.containsKey(what);

  /// Saving [what] failed with [e]. [retry] saves its newest version, and
  /// reports here again. [where] says what it is for the error log (a few
  /// words, nothing of the user's).
  void failed(
    Object what,
    String where,
    Object e,
    StackTrace? stack,
    Future<void> Function() retry,
  ) {
    final full = isStorageFull(e);
    _failing[what] = (
      cause: full ? SaveCause.full : SaveCause.other,
      retry: retry,
    );
    // With the space set aside given back, there may be room at once.
    final freed = full && SaveReserve.release();
    if (_open) {
      debugPrint('Still not saved ($where): $e');
    } else {
      _open = true;
      ErrorLog.recordAgain(where, e, stack);
    }
    if (freed) {
      _timer?.cancel();
      _timer = Timer(Duration.zero, _tick);
    } else {
      _timer ??= Timer(retryEvery, _tick);
    }
    notifyListeners();
  }

  /// [what] is saved, or there's nothing of it left to save.
  void saved(Object what) {
    final was = cause;
    if (_failing.remove(what) == null) return;
    ErrorLog.writeHeld();
    if (!unsaved) {
      _timer?.cancel();
      _timer = null;
      if (was == SaveCause.full) {
        _low = true;
        unawaited(lookForRoom());
      } else {
        _open = false;
      }
    }
    notifyListeners();
  }

  void _tick() {
    _timer = null;
    unawaited(retryNow());
  }

  /// Tries everything that isn't saved again, one at a time: something
  /// that can't be saved never holds up the rest.
  Future<void> retryNow() => _retrying ??= _retry().whenComplete(() {
    _retrying = null;
    if (unsaved) _timer ??= Timer(retryEvery, _tick);
  });

  Future<void> _retry() async {
    for (final MapEntry(key: what, value: f) in _failing.entries.toList()) {
      if (!holds(what)) continue;
      try {
        await f.retry();
      } on Object catch (e) {
        debugPrint('Saving again failed: $e');
      }
    }
  }

  /// Ends [low] once there's plenty of room again, with space set aside
  /// anew; else looks again later.
  Future<void> lookForRoom() async {
    if (!_low) return;
    final room = await SaveReserve.hasRoom();
    if (!_low || unsaved) return;
    if (room == false) {
      _look ??= Timer(lookEvery, () {
        _look = null;
        unawaited(lookForRoom());
      });
      return;
    }
    _look?.cancel();
    _look = null;
    _low = _open = false;
    notifyListeners();
    // Not known: left for the next launch.
    if (room ?? false) await SaveReserve.make();
  }

  /// Forgets everything (tests, with `AppStorage.reset`).
  void reset() {
    _timer?.cancel();
    _look?.cancel();
    _timer = _look = null;
    _failing.clear();
    _open = _low = false;
  }
}

/// Saves [json], as it is when the save happens, to [file] in one piece (a
/// full disk never leaves half of it). A failure goes to [SaveTrouble],
/// which tries again; [where] names it in the error log.
void saveJsonFile(File file, String where, Object? Function() json) {
  final what = file.path;
  try {
    final tmp = File('$what.tmp')
      ..writeAsStringSync(jsonEncode(json()), flush: true);
    tmp.renameSync(what);
    SaveTrouble.shared.saved(what);
  } on Object catch (e, stack) {
    SaveTrouble.shared.failed(
      what,
      where,
      e,
      stack,
      () async => saveJsonFile(file, where, json),
    );
  }
}
