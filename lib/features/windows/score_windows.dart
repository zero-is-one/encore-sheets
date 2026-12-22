import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/models/setlist.dart';
import '../../core/storage/app_storage.dart';
import 'score_window_link.dart';

/// Opening a score in a window of its own, beside the main app: a second
/// reader that keeps its own score and page (see `score_window_main.dart`).
///
/// The native side ("encore/score_windows") owns the windows: Android
/// opens a ScoreWindowActivity per window (split screen, freeform
/// windows), iPad a scene, macOS and Windows a desktop window. Each runs
/// its own Flutter engine from `scoreWindowMain`, given the score's uid
/// and page; the window reads the library itself. Where a platform has no
/// score windows, [supported] stays false and New window isn't shown.
///
/// A window saves nothing itself. Its bookmark edits and Display card
/// changes go to the main app, which saves them ([ScoreWindowLink]: a port
/// found by name, as every engine shares the app's process); the main app
/// starts taking them at launch.
class ScoreWindows {
  static final shared = ScoreWindows();

  static const _channel = MethodChannel('encore/score_windows');

  /// This platform can open score windows (asked once, at launch).
  bool supported = false;

  /// Asks the platform whether it can open score windows.
  Future<void> init() async {
    try {
      supported = await _channel.invokeMethod<bool>('supported') ?? false;
    } on MissingPluginException {
      supported = false;
    } on Object catch (e) {
      debugPrint('Score windows: $e');
      supported = false;
    }
  }

  /// Whether New window is offered for [score]: supported here, and its PDF
  /// is in the library folder.
  bool canOpen(Score score) =>
      supported && score.uid.isNotEmpty && !Library.isMissing(score);

  /// Opens [score] in a new window on 0-based [page] (null: where it was
  /// left). Saves pending changes first, so the window reads the latest
  /// library. False if no window opened.
  Future<bool> open(Score score, {int? page}) async {
    if (!canOpen(score)) return false;
    try {
      await AppStorage.flush();
      return await _channel.invokeMethod<bool>(
            'open',
            scoreWindowRequest(score, page: page),
          ) ??
          false;
    } on Object catch (e) {
      debugPrint('Could not open a score window: $e');
      return false;
    }
  }

  /// Whether Open in window is offered for [setlist]: supported here,
  /// and its first score can open in a window.
  bool canOpenSetlist(Setlist setlist) =>
      supported &&
      setlist.uid.isNotEmpty &&
      switch (setlist.availableEntries) {
        [final first, ...] => canOpen(first.score),
        _ => false,
      };

  /// Opens [setlist] in a new window, reading from its first score. Saves
  /// pending changes first. False if no window opened.
  Future<bool> openSetlist(Setlist setlist) async {
    if (!canOpenSetlist(setlist)) return false;
    try {
      await AppStorage.flush();
      return await _channel.invokeMethod<bool>(
            'open',
            setlistWindowRequest(setlist),
          ) ??
          false;
    } on Object catch (e) {
      debugPrint('Could not open a setlist window: $e');
      return false;
    }
  }
}

/// Marks a setlist's uid where a window is given a score's: the native
/// side passes it through as it is (its uid check allows ':').
const setlistWindowPrefix = 'set:';

/// [setlist] as a window's uid: marked with [setlistWindowPrefix], then the
/// [slot] being read, if any (`set:4:<uid>`).
String setlistWindowUid(Setlist setlist, {int? slot}) =>
    '$setlistWindowPrefix${slot == null || slot < 0 ? '' : '$slot:'}'
    '${setlist.uid}';

/// The setlist's uid and slot (null: its first score) in a window's [uid];
/// null when that's a score's.
({String uid, int? slot})? parseSetlistWindowUid(String uid) {
  if (!uid.startsWith(setlistWindowPrefix)) return null;
  final rest = uid.substring(setlistWindowPrefix.length);
  final m = RegExp(r'^(\d{1,6}):(.+)$').firstMatch(rest);
  return m == null
      ? (uid: rest, slot: null)
      : (uid: m[2]!, slot: int.parse(m[1]!));
}

/// What the native side is given to open a window on a setlist: its uid,
/// marked with [setlistWindowPrefix], and its name.
@visibleForTesting
Map<String, String> setlistWindowRequest(Setlist setlist) => {
  'uid': setlistWindowUid(setlist),
  'title': setlist.name,
  'page': '',
};

/// What the native side is given to open a window: the score's uid (the
/// window looks it up in the library), its title (the window's title until
/// the reader starts) and the page ('' for where it was left).
@visibleForTesting
Map<String, String> scoreWindowRequest(Score score, {int? page}) => {
  'uid': score.uid,
  'title': score.title,
  'page': page == null || page < 0 ? '' : '$page',
};
