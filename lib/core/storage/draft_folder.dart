import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../error_log.dart';
import 'app_storage.dart';
import 'replace_file.dart';

/// Work half done (photos being scanned, pages being rearranged) kept on
/// disk, as a tablet's system may end the app while it's hidden: offered
/// when its screen next opens, and deleted once it's saved or discarded.
///
/// In `drafts`, beside the library folder rather than in it, so it stays on
/// this device: sync, backups and restores don't see it. Does nothing when
/// storage isn't initialised, as in tests, or only read.
class DraftFolder {
  DraftFolder(this.name);

  final String name;

  static const _index = 'draft.json';

  /// One thing at a time, in the order asked for, whoever asks.
  static Future<void> _queue = Future.value();

  /// Waits for nothing asked for before: that belongs to an earlier test.
  @visibleForTesting
  static void reset() => _queue = Future.value();

  Directory? get _dir {
    final root = AppStorage.root;
    if (root == null || AppStorage.readOnly) return null;
    return Directory([root.parent.path, 'drafts', name].join('/'));
  }

  Future<void> _later(Future<void> Function(Directory dir) task) {
    final dir = _dir;
    if (dir == null) return Future.value();
    return _queue = _queue.then((_) async {
      try {
        await task(dir);
      } on Object catch (e, stack) {
        ErrorLog.record('keeping a draft', e, stack);
      }
    });
  }

  /// Keeps [bytes] as [file], for the draft [put] writes after it.
  Future<void> putFile(String file, Uint8List bytes) =>
      _later((dir) => replaceFile(File('${dir.path}/$file'), bytes));

  /// Writes the draft itself, which says what its files are.
  Future<void> put(Map<String, Object?> draft) => _later(
    (dir) => replaceFile(
      File('${dir.path}/$_index'),
      utf8.encode(jsonEncode(draft)),
    ),
  );

  /// The draft kept; null when there's none, or it can't be read.
  Future<Map<String, Object?>?> read() async {
    Map<String, Object?>? draft;
    await _later((dir) async {
      final file = File('${dir.path}/$_index');
      if (!file.existsSync()) return;
      draft = (jsonDecode(await file.readAsString()) as Map).cast();
    });
    return draft;
  }

  /// One of the draft's files; null when it's gone.
  Future<Uint8List?> readFile(String file) async {
    Uint8List? bytes;
    await _later((dir) async {
      final f = File('${dir.path}/$file');
      if (f.existsSync()) bytes = await f.readAsBytes();
    });
    return bytes;
  }

  /// Deletes the draft and its files.
  Future<void> clear() => _later((dir) async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });
}
