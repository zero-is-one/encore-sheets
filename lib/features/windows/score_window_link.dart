import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/display_modes.dart';
import '../reader/marks/score_marks.dart';
import 'window_edits.dart';

/// The main app's port, as score windows look it up.
@visibleForTesting
const mainPortName = 'encore.main';

/// How score windows hand the main app the edits they can't save
/// themselves (bookmarks, practice notes, and the Display card: see [WindowEdit]).
///
/// Every score window's engine runs in the main app's process, and so in
/// its Dart VM: the main app registers a port by name ([mainPortName],
/// [IsolateNameServer]), and a window looks it up and sends it plain-value
/// messages, with a port of its own for the answers. No native code is
/// involved. The main app applies and saves each edit, as if it had been
/// made in its own reader (which shows it), answers the window with what
/// it saved, and passes that on to the other score windows open.
///
/// If the main app can't be reached (its engine has gone) or doesn't
/// answer in time, the change stays in the window and a toast says it
/// wasn't saved.
abstract final class ScoreWindowLink {
  /// How long a window waits for the main app to answer.
  static const wait = Duration(seconds: 3);

  // The main app's side.

  static ReceivePort? _main;

  /// The score windows that said hello, and haven't said goodbye.
  static final _windows = <SendPort>{};

  /// The main app starts taking score windows' edits.
  static void listen() {
    if (_main != null) return;
    final port = _main = ReceivePort();
    IsolateNameServer.removePortNameMapping(mainPortName);
    IsolateNameServer.registerPortWithName(port.sendPort, mainPortName);
    port.listen((m) {
      if (m is Map) _received(m);
    });
  }

  /// The main app stops taking edits (tests).
  @visibleForTesting
  static void close() {
    IsolateNameServer.removePortNameMapping(mainPortName);
    _main?.close();
    _main = null;
    _windows.clear();
  }

  static void _received(Map<Object?, Object?> m) {
    final from = m['inbox'];
    if (from is! SendPort) return;
    switch (m['type']) {
      case 'hello':
        _windows.add(from);
        return;
      case 'bye':
        _windows.remove(from);
        return;
    }
    _windows.add(from);
    Map<String, Object?>? saved;
    try {
      saved = applyWindowEdit(m);
    } on Object catch (e) {
      debugPrint('Score window edit not saved: $e');
    }
    from.send({...?saved, 'seq': m['seq'], 'ok': saved != null});
    if (saved == null) return;
    for (final w in _windows) {
      if (w != from) w.send(saved);
    }
  }

  // A score window's side.

  static ReceivePort? _inbox;
  static int _seq = 0;
  static final _pending = <int, Completer<bool>>{};

  /// The last edit sent of each kind (per score for bookmarks and notes): an older
  /// one's answer isn't taken, as a newer change is on its way.
  static final _latest = <String, int>{};

  /// The window's navigator, for the toast when an edit isn't saved.
  static final navigator = GlobalKey<NavigatorState>();

  /// A score window starts handing its edits to the main app.
  static void start() {
    if (_inbox != null) return;
    final inbox = _inbox = ReceivePort();
    inbox.listen((m) {
      if (m is Map) _answered(m);
    });
    ScoreMarks.relay = (marks, {songbook}) {
      final uid = Library.shared.tryById(marks.id)?.uid;
      if (uid == null) return;
      unawaited(send(bookmarksEdit(marks, uid, songbook: songbook)));
    };
    ScoreNotes.relay = (marks) {
      final uid = Library.shared.tryById((marks as ScoreMarks).id)?.uid;
      if (uid != null) unawaited(send(notesEdit(marks, uid)));
    };
    DisplayModes.relay = () => unawaited(send(displayEdit()));
    _mainPort?.send({'type': 'hello', 'inbox': inbox.sendPort});
  }

  /// The window is closing: the main app stops passing it edits.
  static void stop() {
    final inbox = _inbox;
    if (inbox == null) return;
    _mainPort?.send({'type': 'bye', 'inbox': inbox.sendPort});
    inbox.close();
    _inbox = null;
    ScoreMarks.relay = null;
    ScoreNotes.relay = null;
    DisplayModes.relay = null;
    for (final p in _pending.values) {
      p.complete(false);
    }
    _pending.clear();
  }

  static SendPort? get _mainPort =>
      IsolateNameServer.lookupPortByName(mainPortName);

  static String _kind(Map<Object?, Object?> m) =>
      m['type'] == WindowEdit.display ? 'display' : '${m['type']} ${m['uid']}';

  /// Hands [edit] to the main app. True once it's saved; false, with a
  /// toast, if the main app can't be reached or can't save it.
  static Future<bool> send(Map<String, Object?> edit) async {
    final main = _mainPort;
    final inbox = _inbox;
    if (main == null || inbox == null) {
      _notSaved();
      return false;
    }
    final seq = ++_seq;
    _latest[_kind(edit)] = seq;
    final done = _pending[seq] = Completer<bool>();
    main.send({...edit, 'seq': seq, 'inbox': inbox.sendPort});
    final ok = await done.future.timeout(wait, onTimeout: () => false);
    _pending.remove(seq);
    if (!ok) _notSaved();
    return ok;
  }

  /// The main app answered an edit (`seq`), or passed on another window's.
  static void _answered(Map<Object?, Object?> m) {
    final seq = m['seq'];
    if (seq is int) {
      final ok = m['ok'] == true;
      _pending.remove(seq)?.complete(ok);
      if (!ok || _latest[_kind(m)] != seq) return;
    }
    adoptWindowEdit(m);
  }

  static void _notSaved() {
    final nav = navigator.currentState;
    if (nav == null) return;
    showAppToastIn(nav.overlay!, nav.context.l10n.scoreWindowNotSaved);
  }
}
