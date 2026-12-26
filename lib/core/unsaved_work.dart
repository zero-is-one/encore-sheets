import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'storage/app_storage.dart';
import 'storage/save_trouble.dart';

/// Saves the work of the open screens that save only when they're done
/// (the setlist editor, a note being typed, Rearrange) before something
/// takes them away: a link, or the app closing.
///
/// Closing a desktop app sends no "hidden" or "paused" that arrives in
/// time, so there the native side holds the close (or the end of the
/// Windows session) and asks first ("encore/app_exit": `closing`), for a few
/// seconds at most. The app stays open if not everything could be saved
/// ([onNotSaved]), until it's saved or closed anyway ([close]).
///
/// What only the user can decide about ([Unfinished]) is asked about instead.
abstract final class UnsavedWork {
  /// Each saves its screen's work: null when that's done at once (or
  /// there's none), else a future of whether it could be saved.
  static final List<Future<bool>? Function()> savers = [];

  /// Likewise, of screens over the reader (the setlist editor, Rearrange):
  /// the reader going on under them leaves these alone.
  static final List<Future<bool>? Function()> screens = [];

  /// Each ends what only the app closing ends (a take being recorded): a
  /// link may leave the reader as it is, so [save] doesn't run these. Null
  /// when there's nothing to wait for.
  static final List<Future<void>? Function()> closers = [];

  /// What's open and half done, not to be saved as it is.
  static final unfinished = ValueNotifier<List<Unfinished>>(const []);

  /// Adds [work] to [unfinished] ([on]) or takes it out.
  static void setUnfinished(Unfinished work, {required bool on}) {
    if (on == unfinished.value.contains(work)) return;
    unfinished.value = [
      for (final u in unfinished.value)
        if (u != work) u,
      if (on) work,
    ];
  }

  /// Asks about each of [unfinished] with something to lose, what's being
  /// typed included: whether it may all go. Null when there's nothing to
  /// ask.
  static Future<bool>? mayGo() {
    endTyping();
    final asking = _firstQuestion();
    if (asking == null) return null;
    return () async {
      Future<bool>? next = asking;
      while (next != null) {
        if (!await next) return false;
        next = _firstQuestion();
      }
      return true;
    }();
  }

  static Future<bool>? _firstQuestion() {
    for (final u in unfinished.value) {
      if (u.ask() case final asking?) return asking;
    }
    return null;
  }

  /// Asks what to do when the app was to close and couldn't save; whether
  /// it could ask (else the app closes all the same).
  static bool Function()? onNotSaved;

  /// How long [trySaving] waits: less than the native side does for an
  /// answer (10 seconds), after which it closes the app.
  @visibleForTesting
  static Duration wait = const Duration(seconds: 8);

  static const _channel = MethodChannel('encore/app_exit');

  /// Before a link or a file takes away what's open: asks about what's
  /// [unfinished], then runs the [savers]. Null when nothing has to be
  /// waited for; else done with whether what's open may go.
  static Future<bool>? save() => switch (mayGo()) {
    final asking? => asking.then((go) async => go && (await _save() ?? true)),
    null => _save(),
  };

  static Future<bool>? _save() {
    endTyping();
    return _runSavers();
  }

  /// Leaves the field being typed in, if any: many save what's typed then,
  /// or become [unfinished] with it.
  static void endTyping() {
    final focus = FocusManager.instance.primaryFocus;
    final field = focus?.context?.findAncestorWidgetOfExactType<EditableText>();
    if (focus == null || field == null) return;
    focus.unfocus();
    // Now, not in a microtask: what listens has heard of it on return.
    FocusManager.instance.applyFocusChangesIfNeeded();
  }

  /// The screen in front goes on to something else without asking or
  /// waiting (another score opens in the reader): what's being typed is
  /// kept, and the [savers] run, all but the one that goes on with it
  /// ([but]). [covered]: something else is over it, which keeps the focus,
  /// and its own work ([screens]).
  static void finishTyping({
    Future<bool>? Function()? but,
    bool covered = false,
  }) {
    if (!covered) endTyping();
    _runSavers(but: but, covered: covered)?.ignore();
  }

  static Future<bool>? _runSavers({
    Future<bool>? Function()? but,
    bool covered = false,
  }) {
    final waits = [
      for (final s in [...savers, if (!covered) ...screens])
        if (s != but) ?s(),
    ];
    if (waits.isEmpty) return null;
    return Future.wait(waits).then((all) => !all.contains(false));
  }

  /// The app is closing: saves everything there is. Whether it could.
  static Future<bool> saveAll() async {
    var saved = true;
    try {
      final saving = _save();
      await Future.wait<void>([
        for (final c in [...closers]) ?c(),
        ?saving,
      ]);
      saved = await saving ?? true;
    } on Object catch (e) {
      debugPrint('Closing: could not save all open work: $e');
      saved = false;
    }
    await AppStorage.flush();
    return saved && !SaveTrouble.shared.unsaved;
  }

  /// [saveAll], for a while at most: false too when it fails or hangs.
  static Future<bool> trySaving() async {
    try {
      return await saveAll().timeout(wait, onTimeout: () => false);
    } on Object catch (e) {
      debugPrint('Closing: could not save: $e');
      return false;
    }
  }

  /// Counts the times the user chose to stay in the app ([stay]).
  static int _stayed = 0;

  /// The user stays in the app: a save still under way to close it doesn't
  /// any more, once done.
  static void stay() => _stayed++;

  /// The native side is to close the app: whether it may. With something
  /// [unfinished] it stays open until the user has answered (that may take
  /// longer than the native side waits), the rest being saved already.
  @visibleForTesting
  static Future<bool> closing() async {
    final stayed = _stayed;
    final saved = await trySaving();
    if (stayed != _stayed) return false;
    if (mayGo() case final asking?) {
      unawaited(_closeOnceAsked(asking));
      return false;
    }
    return saved || !(onNotSaved?.call() ?? false);
  }

  static Future<void> _closeOnceAsked(Future<bool> asking) async {
    if (await asking && await closing()) await close();
  }

  /// Tries saving again, and closes the app if that worked.
  static Future<void> retry() async {
    final stayed = _stayed;
    if (await trySaving() && stayed == _stayed) await close();
  }

  /// Closes the app as it is, asking and saving nothing any more.
  static Future<void> close() => _channel.invokeMethod<void>('close');

  /// Has the native side ask before the app closes, where it needs to.
  static Future<void> saveOnExit() async {
    if (!Platform.isWindows && !Platform.isMacOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'closing') return closing();
      throw MissingPluginException(call.method);
    });
    try {
      await _channel.invokeMethod<void>('ready');
    } on Object catch (e) {
      debugPrint('Closing: $e');
    }
  }
}

/// Something half done that isn't saved by itself: edits not confirmed, a
/// drawing. While it's among [UnsavedWork.unfinished], nothing from outside
/// takes the reader away without asking.
class Unfinished {
  Unfinished(this._ask);

  /// Asks whether it may go, and lets go of it if so. Null when there's
  /// nothing to lose.
  final Future<bool>? Function() _ask;
  Future<bool>? _asking;

  /// Asked again while the question shows, it's the same question.
  Future<bool>? ask() => _asking ??= _ask()?.whenComplete(() => _asking = null);
}
