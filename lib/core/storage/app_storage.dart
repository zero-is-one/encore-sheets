import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Where the app keeps its files: JSON documents (library, settings, ink,
/// logbook…) and the score PDFs. Until [init] runs (as in tests) nothing is
/// read or written and every document starts empty.
abstract final class AppStorage {
  static Directory? _root;
  static final Map<String, Timer> _pending = {};
  static final Map<String, Object?> _latest = {};

  /// The library folder, or null when running in memory.
  static Directory? get root => _root;

  static bool get persistent => _root != null;

  /// Opens (and creates) the app's library folder, or [dir] if given.
  static Future<void> init({Directory? dir}) async {
    final base = dir ?? await getApplicationSupportDirectory();
    final root = Directory('${base.path}${Platform.pathSeparator}library');
    await root.create(recursive: true);
    _root = root;
  }

  /// Forgets the folder (tests).
  @visibleForTesting
  static void reset() {
    for (final t in _pending.values) {
      t.cancel();
    }
    _pending.clear();
    _latest.clear();
    beforeFlush.clear();
    _root = null;
  }

  /// [relative] ("scores/3.pdf") inside the library folder.
  static File file(String relative) {
    final root = _root;
    if (root == null) throw StateError('Storage is not initialised');
    return File('${root.path}/$relative');
  }

  /// Reads document [name] ("library" → library.json); null if missing or
  /// unreadable.
  static Map<String, Object?>? read(String name) {
    if (_latest.containsKey(name)) {
      return _latest[name] as Map<String, Object?>?;
    }
    final root = _root;
    if (root == null) return null;
    final f = File('${root.path}/$name.json');
    if (!f.existsSync()) return null;
    try {
      return (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>();
    } on Object catch (e) {
      debugPrint('Could not read $name.json: $e');
      return null;
    }
  }

  /// Saves document [name] shortly (writes within half a second collapse
  /// into one).
  static void write(String name, Map<String, Object?> json) {
    if (_root == null) return;
    _latest[name] = json;
    _pending[name]?.cancel();
    _pending[name] = Timer(
      const Duration(milliseconds: 400),
      () => _flush(name),
    );
  }

  /// Run by [flush] first, so documents kept up to date by hand (such as
  /// preferences) are written too.
  static final List<void Function()> beforeFlush = [];

  /// Writes every pending document now.
  static Future<void> flush() async {
    for (final f in beforeFlush) {
      f();
    }
    for (final name in [..._pending.keys]) {
      _pending.remove(name)?.cancel();
      await _flush(name);
    }
  }

  static Future<void> _flush(String name) async {
    _pending.remove(name);
    final root = _root;
    final json = _latest.remove(name);
    if (root == null || json == null) return;
    final f = File('${root.path}/$name.json');
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(json));
    await tmp.rename(f.path);
  }

  /// Drops unsaved writes (after the files were replaced by a restore).
  static void discardPending() {
    for (final t in _pending.values) {
      t.cancel();
    }
    _pending.clear();
    _latest.clear();
  }

  /// Deletes document [name].
  static void remove(String name) {
    _pending.remove(name)?.cancel();
    _latest.remove(name);
    final root = _root;
    if (root == null) return;
    final f = File('${root.path}/$name.json');
    if (f.existsSync()) f.deleteSync();
  }
}
