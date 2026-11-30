import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../library/library.dart';
import 'app_storage.dart';

/// A local snapshot: when it was taken, why, and how many scores it holds.
typedef Snapshot = ({File file, DateTime taken, String reason, int scores});

/// Backups (zips of the library folder) and local snapshots (the same
/// without PDFs, kept on the device, newest [keepSnapshots]).
abstract final class Backups {
  static const keepSnapshots = 10;

  /// Zips the library folder: every document, and the score PDFs when
  /// [full]. [onProgress] gets 0–1.
  static Future<Uint8List> create({
    required bool full,
    void Function(double)? onProgress,
    bool Function(String relative)? include,
    bool record = true,
  }) async {
    await AppStorage.flush();
    final root = AppStorage.root;
    if (root == null) throw StateError('Nothing is saved on this device');
    final files = [
      for (final e in root.listSync(recursive: true))
        if (e is File && !e.path.endsWith('.tmp')) e,
    ]..removeWhere((f) => !full && f.path.toLowerCase().endsWith('.pdf'));
    String rel(File f) => f.path
        .substring(root.path.length + 1)
        .replaceAll(Platform.pathSeparator, '/');
    if (include != null) files.removeWhere((f) => !include(rel(f)));
    final a = Archive();
    for (final (i, f) in files.indexed) {
      final bytes = await f.readAsBytes();
      a.addFile(ArchiveFile(rel(f), bytes.length, bytes));
      onProgress?.call((i + 1) / files.length);
    }
    final info = utf8.encode(
      jsonEncode({
        'format': 'encorebackup',
        'version': 1,
        'full': full,
        'created': DateTime.now().toIso8601String(),
        'scores': Library.shared.scores.length,
      }),
    );
    a.addFile(ArchiveFile('backup.json', info.length, info));
    final zip = Uint8List.fromList(ZipEncoder().encode(a));
    if (record) {
      AppStorage.write('backup', {
        'last': DateTime.now().toIso8601String(),
        'bytes': zip.length,
        'full': full,
      });
    }
    return zip;
  }

  /// When the last backup was made and how big it was.
  static ({DateTime at, int bytes, bool full})? get last {
    final j = AppStorage.read('backup');
    final at = DateTime.tryParse(j?['last'] as String? ?? '');
    if (j == null || at == null) return null;
    return (at: at, bytes: j['bytes'] as int? ?? 0, full: j['full'] == true);
  }

  /// Puts a backup's files back. Without [settings], `prefs.json` is left
  /// as it is. A backup without PDFs keeps the PDFs already here. Reload
  /// the library and preferences afterwards.
  static Future<void> restore(
    Uint8List zip, {
    bool settings = true,
    bool Function(String relative)? keep,
  }) async {
    final a = ZipDecoder().decodeBytes(zip);
    final info = a.findFile('backup.json');
    if (info == null) {
      throw const FormatException("That file isn't an Encore backup");
    }
    final full =
        (jsonDecode(utf8.decode(info.content as List<int>)) as Map)['full'] ==
        true;
    await AppStorage.flush();
    final root = AppStorage.root!;
    // Snapshot first, so a restore can be undone.
    await snapshot('Before restore');
    for (final e in root.listSync(recursive: true)) {
      if (e is! File) continue;
      final name = e.path.toLowerCase();
      final relative = e.path
          .substring(root.path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (keep?.call(relative) ?? false) continue;
      if (!full && name.endsWith('.pdf')) continue;
      if (!settings && name.endsWith('${Platform.pathSeparator}prefs.json')) {
        continue;
      }
      e.deleteSync();
    }
    for (final f in a.files) {
      if (!f.isFile || f.name == 'backup.json') continue;
      if (!settings && f.name == 'prefs.json') continue;
      if (keep?.call(f.name) ?? false) continue;
      final out = AppStorage.file(f.name);
      await out.parent.create(recursive: true);
      await out.writeAsBytes(f.content as List<int>);
    }
    AppStorage.discardPending();
  }

  static Directory? get _snapshotDir {
    final root = AppStorage.root;
    return root == null
        ? null
        : Directory('${root.parent.path}${Platform.pathSeparator}snapshots');
  }

  /// Saves a metadata-only snapshot named for [reason], and drops the
  /// oldest beyond [keepSnapshots].
  static Future<void> snapshot(String reason) async {
    final dir = _snapshotDir;
    if (dir == null) return;
    await dir.create(recursive: true);
    final zip = await create(full: false, record: false);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final safe = reason.replaceAll(RegExp('[^A-Za-z0-9 ]'), '');
    await File(
      '${dir.path}${Platform.pathSeparator}${stamp}_${Library.shared.scores.length}_$safe.zip',
    ).writeAsBytes(zip);
    final all = await snapshots();
    for (final s in all.skip(keepSnapshots)) {
      s.file.deleteSync();
    }
  }

  /// Takes the day's automatic snapshot, unless one was taken today.
  static Future<void> dailySnapshot() async {
    final all = await snapshots();
    final now = DateTime.now();
    if (all.isNotEmpty) {
      final t = all.first.taken;
      if (t.year == now.year && t.month == now.month && t.day == now.day) {
        return;
      }
    }
    await snapshot('Automatic');
  }

  /// Local snapshots, newest first.
  static Future<List<Snapshot>> snapshots() async {
    final dir = _snapshotDir;
    if (dir == null || !dir.existsSync()) return const [];
    final out = <Snapshot>[];
    for (final e in dir.listSync()) {
      if (e is! File || !e.path.endsWith('.zip')) continue;
      final name = e.uri.pathSegments.last.replaceAll('.zip', '');
      final parts = name.split('_');
      final ms = int.tryParse(parts.first);
      if (ms == null) continue;
      out.add((
        file: e,
        taken: DateTime.fromMillisecondsSinceEpoch(ms),
        scores: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
        reason: parts.length > 2 ? parts.sublist(2).join('_') : 'Snapshot',
      ));
    }
    out.sort((a, b) => b.taken.compareTo(a.taken));
    return out;
  }
}
