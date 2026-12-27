import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/storage/backup.dart';
import '../../core/storage/edit_hold.dart';
import '../../core/unsaved_work.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/display_modes.dart';
import '../reader/marks/score_marks.dart';
import '../reader/marks/setlist_notes.dart';
import 'score_window_host.dart';
import 'window_edits.dart';

/// The main app's port, as score windows look it up.
@visibleForTesting
const mainPortName = 'encore.main';

typedef _WindowEdit = ({
  SendPort from,
  Map<Object?, Object?> edit,
  int? score,
  Library library,
});

/// How score windows hand the main app the edits they can't save
/// themselves (bookmarks, practice notes, setlists' notes, and the Display card: see
/// [WindowEdit]).
///
/// Every score window's engine runs in the main app's process, and so in
/// its Dart VM: the main app registers a port by name ([mainPortName],
/// [IsolateNameServer]), and a window looks it up and sends it plain-value
/// messages, with a port of its own for the answers. No native code is
/// involved. The main app applies and saves each edit, as if it had been
/// made in its own reader (which shows it), and answers the window with
/// what it has then. Whatever changes a score's marks or the display modes
/// in the main app, it tells every score window open, so none goes on with
/// older ones.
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

  /// The scores (ids, in [_library]) the windows named, by window and the
  /// uid it knows: a first sync may give a score the uid it has on another
  /// device, and a window that's open goes on with the old one.
  static final _named = <(SendPort, String), int>{};
  static Library? _library;

  /// The page changes ([ScoreMarks.onReread]) each window was told of and
  /// hasn't followed yet, in order: what arrives from it is still for the
  /// pages before those.
  static final _toFollow = <SendPort, List<Map<int, List<int?>>>>{};

  /// The score window [from] means by [uid].
  static Score? _scoreOf(SendPort from, Object? uid) {
    if (uid is! String) return null;
    final library = Library.shared;
    if (!identical(_library, library)) _named.clear();
    _library = library;
    final id = _named[(from, uid)] ?? library.scoreByUid(uid)?.id;
    if (id == null) return null;
    _named[(from, uid)] = id;
    return library.tryById(id);
  }

  /// The main app starts taking score windows' edits.
  static void listen() {
    if (_main != null) return;
    final port = _main = ReceivePort();
    IsolateNameServer.removePortNameMapping(mainPortName);
    IsolateNameServer.registerPortWithName(port.sendPort, mainPortName);
    port.listen((m) {
      if (m is Map) _received(m);
    });
    Backups.beforeReplacing = closeWindows;
    UnsavedWork.closers.add(_takeTyped);
    ScoreMarks.onSaved = (marks) {
      if (_windows.isEmpty) return;
      final uid = Library.shared.tryById(marks.id)?.uid ?? '';
      if (uid.isEmpty) return;
      final update = marksUpdate(marks, uid);
      _tell(update);
      if (!identical(_library, Library.shared)) return;
      for (final MapEntry(key: (window, name), value: id) in _named.entries) {
        if (id != marks.id || name == uid) continue;
        window.send({...update, 'uid': name});
      }
    };
    // After a sync or a restore, a window asks for the marks it holds.
    ScoreMarks.onReread = (moved) {
      // The edits held so far are for the pages as they were.
      for (final (i, e) in _held.indexed) {
        if (moved[e.score] case final order?) {
          _held[i] = _edit(e.from, movedEdit(e.edit, order), e.score);
        }
      }
      for (final w in _windows) {
        (_toFollow[w] ??= []).add(moved);
      }
      _tell({'type': 'reread', 'moved': moved});
      if (_windows.isNotEmpty) _tell(displayEdit());
    };
    DisplayModes.relay = () {
      if (_windows.isNotEmpty) _tell(displayEdit());
    };
  }

  /// Closes the score windows, and waits (a while) until each has let go of
  /// the library's files.
  static Future<void> closeWindows() async {
    _tell({'type': 'close'});
    for (var i = 0; i < 100 && _windows.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    // One that never answered has gone.
    _windows.clear();
  }

  /// The windows asked for what's being typed in them that haven't
  /// answered, and what waits for them.
  static final _asked = <SendPort>{};
  static Completer<void>? _answers;

  /// The app is closing: the windows hand over what's being typed in them,
  /// to be saved with the rest. One that doesn't answer is soon given up.
  static Future<void>? _takeTyped() {
    if (_windows.isEmpty) return _applying;
    final answers = _answers ??= Completer<void>();
    _asked.addAll(_windows);
    _tell({'type': 'handOver'});
    return answers.future
        .timeout(const Duration(seconds: 1), onTimeout: () {})
        .then((_) => _applying);
  }

  static void _handedOver(SendPort window) {
    _asked.remove(window);
    if (_asked.isNotEmpty) return;
    _answers?.complete();
    _answers = null;
  }

  static void _tell(Map<String, Object?> message) {
    for (final w in _windows) {
      w.send(message);
    }
  }

  /// The main app stops taking edits (tests).
  @visibleForTesting
  static void close() {
    IsolateNameServer.removePortNameMapping(mainPortName);
    _main?.close();
    _main = null;
    _windows.clear();
    _asked.clear();
    _answers = null;
    _held.clear();
    _named.clear();
    _toFollow.clear();
    UnsavedWork.closers.remove(_takeTyped);
    Backups.beforeReplacing = null;
    ScoreMarks.onSaved = null;
    ScoreMarks.onReread = null;
    DisplayModes.relay = null;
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
        _named.removeWhere((name, _) => name.$1 == from);
        _toFollow.remove(from);
        _handedOver(from);
        return;
      case 'handed':
        _handedOver(from);
        return;
      case 'followed':
        _toFollow[from]?.removeAt(0);
        return;
      case 'ask':
        unawaited(_answer(from, m['uid'], _scoreOf(from, m['uid'])?.id));
        return;
    }
    _windows.add(from);
    final score = _scoreOf(from, m['uid'])?.id;
    var now = m;
    for (final moved in _toFollow[from] ?? const <Map<int, List<int?>>>[]) {
      if (moved[score] case final order?) now = movedEdit(now, order);
    }
    final edit = _edit(from, now, score);
    if (!EditHold.on && _applying == null) return _apply(edit);
    // A sync is writing: it would go over the edit, or the edit over what
    // just came.
    from.send({'type': 'held', 'seq': m['seq']});
    _held.add(edit);
    _applying ??= _applyHeld();
  }

  /// Edit [edit] of window [from], and the score it's of (its id in
  /// [library]): by the time it's saved the window may be gone, or the
  /// score have another uid.
  static _WindowEdit _edit(
    SendPort from,
    Map<Object?, Object?> edit,
    int? score,
  ) => (from: from, edit: edit, score: score, library: Library.shared);

  /// Sends window [window] the marks of [score], which it knows as [uid]:
  /// not those a sync is writing before it's told of their pages.
  static Future<void> _answer(SendPort window, Object? uid, int? score) async {
    if (EditHold.on) await EditHold.over;
    if (score == null || Library.shared.tryById(score) == null) return;
    window.send(marksUpdate(ScoreMarks.of(score), uid! as String));
  }

  /// Edits that wait until a sync has written its changes, in order.
  static final _held = <_WindowEdit>[];

  /// Under way while there are any.
  static Future<void>? _applying;

  static Future<void> _applyHeld() async {
    while (_held.isNotEmpty) {
      await EditHold.over;
      if (_held.isEmpty) break;
      _apply(_held.removeAt(0));
    }
    _applying = null;
  }

  static void _apply(_WindowEdit e) {
    final (:from, edit: m, :score, :library) = e;
    Map<String, Object?>? saved;
    final uid = m['uid'];
    try {
      // Another library may have another score with that id.
      final now = score != null && identical(library, Library.shared)
          ? library.tryById(score)
          : null;
      saved = applyWindowEdit({...m, 'uid': now?.uid});
    } on Object catch (e) {
      debugPrint('Score window edit not saved: $e');
    }
    from.send({...?saved, 'uid': ?uid, 'seq': m['seq'], 'ok': saved != null});
    // (Marks go to every window as they're saved.)
    if (saved == null || saved['type'] != WindowEdit.display) return;
    for (final w in _windows) {
      if (w != from) w.send(saved);
    }
  }

  // A score window's side.

  static ReceivePort? _inbox;
  static int _seq = 0;
  static final _pending =
      <int, ({String kind, Completer<bool> done, Completer<void> held})>{};

  /// The display modes as the main app last had them.
  static Map<String, Object?> _display = const {};

  /// The last edit sent of each kind (a score's marks, or the display
  /// modes): an older one's answer isn't taken, as a newer change is on its
  /// way.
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
      final edit = bookmarksEdit(marks, uid, songbook: songbook);
      unawaited(_hand(marks, 'bookmarks', edit));
    };
    ScoreNotes.relay = (notes) {
      final marks = notes as ScoreMarks;
      final uid = Library.shared.tryById(marks.id)?.uid;
      if (uid == null) return;
      unawaited(_hand(marks, 'notes', notesEdit(marks, uid)));
    };
    SetlistNotes.relay = (setlist, was, now) =>
        unawaited(send(setlistNotesEdit(setlist, was, now)));
    _display = displayEdit();
    DisplayModes.relay = () async {
      final was = _display;
      final edit = displayEdit(was: was);
      _display = edit;
      if (!await send(edit) && identical(_display, edit)) _display = was;
    };
    _mainPort?.send({'type': 'hello', 'inbox': inbox.sendPort});
    // What the main app hasn't saved yet, or changed since.
    ScoreMarks.onRead = _ask;
    ScoreMarks.loaded.forEach(_ask);
  }

  /// Sends [edit], a change to [part] of [marks]. The next one is told from
  /// it, unless it isn't saved.
  static Future<void> _hand(
    ScoreMarks marks,
    String part,
    Map<String, Object?> edit,
  ) async {
    final sent = marks.saved = {...?marks.saved, part: edit[part]};
    if (!await send(edit) && identical(marks.saved, sent)) {
      marks.saved = {...sent, part: edit['was']};
    }
  }

  /// Asks the main app for [marks] as it has them.
  static void _ask(ScoreMarks marks) {
    final uid = Library.shared.tryById(marks.id)?.uid;
    final inbox = _inbox;
    if (uid == null || inbox == null) return;
    _mainPort?.send({'type': 'ask', 'uid': uid, 'inbox': inbox.sendPort});
  }

  /// The window is closing: hands over what's still being typed, and waits
  /// (a while: the native window doesn't wait long either) until the main
  /// app has what's on its way, saved or to be.
  static Future<void> handOver() async {
    if (_inbox == null) return;
    _sendTyped();
    await Future.wait([
      for (final p in _pending.values)
        Future.any<void>([p.done.future, p.held.future]),
    ]).timeout(const Duration(seconds: 1), onTimeout: () => const []);
  }

  static void _sendTyped() {
    // A bookmark being edited, too.
    UnsavedWork.finishTyping();
    for (final marks in ScoreMarks.loaded) {
      marks
        ..keepDraft()
        ..saveTyped();
    }
    SetlistNotes.keepTyped();
  }

  /// The window is closing: it takes no more edits. The main app hears of
  /// it once the returned call is made, when the library's files are let
  /// go of.
  static VoidCallback stop() {
    final inbox = _inbox;
    if (inbox == null) return () {};
    final bye = {'type': 'bye', 'inbox': inbox.sendPort};
    inbox.close();
    _inbox = null;
    ScoreMarks.relay = null;
    ScoreMarks.onRead = null;
    ScoreNotes.relay = null;
    SetlistNotes.relay = null;
    DisplayModes.relay = null;
    for (final p in _pending.values) {
      p.done.complete(false);
    }
    _pending.clear();
    return () => _mainPort?.send(bye);
  }

  static SendPort? get _mainPort =>
      IsolateNameServer.lookupPortByName(mainPortName);

  static String _kind(Map<Object?, Object?> m) => switch (m['type']) {
    WindowEdit.display => 'display',
    WindowEdit.setlistNotes => 'setlist ${m['setlist']}',
    _ => '${m['uid']}',
  };

  /// Hands [edit] to the main app. True once it's saved (after a sync that's
  /// writing, however long that takes); false, with a toast, if the main app
  /// can't be reached or can't save it.
  static Future<bool> send(Map<String, Object?> edit) async {
    final main = _mainPort;
    final inbox = _inbox;
    if (main == null || inbox == null) {
      _notSaved();
      return false;
    }
    final seq = ++_seq;
    _latest[_kind(edit)] = seq;
    final done = Completer<bool>();
    final held = Completer<void>();
    _pending[seq] = (kind: _kind(edit), done: done, held: held);
    main.send({...edit, 'seq': seq, 'inbox': inbox.sendPort});
    final ok = await done.future.timeout(
      wait,
      onTimeout: () => held.isCompleted ? done.future : false,
    );
    _pending.remove(seq);
    if (!ok) _notSaved();
    return ok;
  }

  /// The main app answered an edit (`seq`), or changed something itself.
  static void _answered(Map<Object?, Object?> m) {
    if (m['type'] == 'reread') {
      final moved = m['moved']! as Map;
      for (final marks in ScoreMarks.loaded) {
        if (moved[marks.id] case final List<Object?> order) {
          marks.followPages(order.cast());
        }
        _ask(marks);
      }
      _mainPort?.send({'type': 'followed', 'inbox': _inbox?.sendPort});
      return;
    }
    if (m['type'] == 'handOver') {
      _sendTyped();
      _mainPort?.send({'type': 'handed', 'inbox': _inbox?.sendPort});
      return;
    }
    if (m['type'] == 'close') {
      unawaited(ScoreWindowHost.close());
      return;
    }
    final seq = m['seq'];
    if (m['type'] == 'held') {
      _pending[seq]?.held.complete();
      return;
    }
    if (seq is int) {
      final ok = m['ok'] == true;
      _pending.remove(seq)?.done.complete(ok);
      if (!ok || _latest[_kind(m)] != seq) return;
    } else if (_pending.values.any((p) => p.kind == _kind(m))) {
      // From before the change on its way: its answer has this too.
      return;
    }
    adoptWindowEdit(m);
    if (m['type'] == WindowEdit.display) _display = displayEdit();
  }

  static void _notSaved() {
    final nav = navigator.currentState;
    if (nav == null) return;
    showAppToastIn(nav.overlay!, nav.context.l10n.scoreWindowNotSaved);
  }
}
