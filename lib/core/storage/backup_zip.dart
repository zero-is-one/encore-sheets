part of 'backup.dart';

/// A backup to read: in memory, or the file at [path].
typedef _Zip = ({Uint8List? bytes, String? path});

/// Reads a backup and puts it back in the library folder. Runs in a
/// background isolate.
abstract final class _BackupZip {
  /// [zip] opened ([use] gets it), its input closed after. Reading a file
  /// in it that isn't as it was put in throws a [FormatException].
  static Future<T> open<T>(_Zip zip, Future<T> Function(Archive a) use) async {
    if (zip.bytes case final bytes?) {
      return use(ZipDecoder().decodeBytes(bytes, verify: true));
    }
    final input = InputFileStream(zip.path!);
    try {
      return await use(ZipDecoder().decodeStream(input, verify: true));
    } finally {
      await input.close();
    }
  }

  /// What [zip] says of itself (`backup.json`), its files, and the files
  /// in the library folder at [root] (paths inside it).
  static Future<
    ({Map<Object?, Object?> info, List<String> names, List<String> here})
  >
  inspect(_Zip zip, String root) => open(zip, (a) async {
    final info = a.findFile('backup.json');
    if (info == null) {
      throw const FormatException("That file isn't an Encore backup");
    }
    // Before anything here is touched.
    for (final f in a.files) {
      if (!BackupContents.isInside(f.name)) {
        throw FormatException('Damaged backup: ${f.name}');
      }
    }
    return (
      info: jsonDecode(utf8.decode(info.content)) as Map,
      names: [
        for (final f in a.files)
          if (f.isFile) f.name,
      ],
      here: [
        for (final e in Directory(root).listSync(recursive: true))
          if (e is File)
            e.path
                .substring(root.length + 1)
                .replaceAll(Platform.pathSeparator, '/'),
      ],
    );
  });

  /// The recordings in the library folder at [root] that putting [zip] back
  /// takes out or changes: all but the [kept] ones and those it holds as
  /// they are here.
  static Future<Set<String>> recordingsGoing(
    _Zip zip,
    String root,
    Set<String> kept,
  ) => open(zip, (a) async {
    final inZip = {for (final f in a.files) f.name: f};
    final out = <String>{};
    for (final e in Directory(root).listSync(recursive: true)) {
      if (e is! File) continue;
      final rel = e.path
          .substring(root.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (!BackupContents.isAudio(rel) || kept.contains(rel)) continue;
      final f = inZip[rel];
      if (f == null || f.size != e.lengthSync() || f.crc32 != await _crc(e)) {
        out.add(rel);
      }
    }
    return out;
  });

  static Future<int> _crc(File f) async {
    var crc = 0;
    await for (final piece in f.openRead()) {
      crc = getCrc32(piece, crc);
    }
    return crc;
  }

  static Future<void> putBack(
    _Zip zip,
    String root, {
    required bool full,
    required Set<BackupPart> parts,
    required Set<String> kept,
  }) => open(zip, (a) async {
    // Left as they are: this device's own files, and the parts not
    // restored. (prefs.json is put together below.)
    bool stays(String relative) {
      if (BackupContents.deviceOnly.contains(relative)) return true;
      if (relative == BackupContents.prefsFile) return true;
      final part = BackupContents.partOf(relative);
      return part != null && !parts.contains(part);
    }

    // Unpacked beside the library first: a full disk or a damaged backup
    // stops it here, with everything still in place.
    final swap = RestoreFiles(root)..begin();
    final staging = swap.staging;
    try {
      final unpacked = <String>[];
      final prefs = File('$root/${BackupContents.prefsFile}');
      final prefsHere = prefs.existsSync() ? prefs.readAsBytesSync() : null;
      // The library first: one that can't be used needn't be unpacked
      // whole.
      final library = a.findFile(LibraryDb.fileName);
      if (library == null) {
        throw const FormatException('Damaged backup: no library');
      }
      for (final f in [library, ...a.files.where((f) => f != library)]) {
        if (!f.isFile || kept.contains(f.name)) continue;
        final out = File('${staging.path}/${f.name}');
        if (f.name == BackupContents.prefsFile) {
          final merged = BackupContents.mergePrefs(prefsHere, f.content, parts);
          if (merged == null) continue;
          out.writeAsBytesSync(merged, flush: true);
        } else {
          if (stays(f.name)) continue;
          await out.parent.create(recursive: true);
          final stream = OutputFileStream(out.path);
          try {
            f.writeContent(stream);
          } finally {
            await stream.close();
          }
          if (out.lengthSync() != f.size) {
            throw FormatException('Damaged backup: ${f.name}');
          }
          if (f == library) {
            if (LibraryDb.isNewer(out)) throw const BackupTooNew();
            if (await LibraryCheck.problemIn(out) case final problem?) {
              throw FormatException('Damaged backup: $problem');
            }
            if (!await LibraryCheck.hasLibrary(out)) {
              throw const FormatException('Damaged backup: no library in it');
            }
          }
        }
        unpacked.add(f.name);
      }
      if (a.findFile(BackupContents.prefsFile) == null) {
        final merged = BackupContents.mergePrefs(
          prefsHere,
          utf8.encode('{}'),
          parts,
        );
        if (merged != null) {
          File('${staging.path}/${BackupContents.prefsFile}')
              .writeAsBytesSync(merged, flush: true);
          unpacked.add(BackupContents.prefsFile);
        }
      }
      File('${staging.path}/${LibraryArrival.fileName}')
          .writeAsStringSync('{}');
      unpacked.add(LibraryArrival.fileName);
      final base = Directory(root).parent.path;
      final now = DateTime.now();
      try {
        swap.swap(
          old: _replaced(
            root,
            full: full,
            stays: (p) => kept.contains(p) || stays(p),
          ),
          incoming: unpacked,
          ready: () => LibraryReplaced.add(base, now),
        );
      } on Object {
        LibraryReplaced.remove(base, now);
        rethrow;
      }
    } finally {
      swap.end();
    }
  });

  /// The library files at [root] a restore replaces: all but those
  /// that stay, and the PDFs when the backup isn't a [full] one.
  static List<String> _replaced(
    String root, {
    required bool full,
    required bool Function(String relative) stays,
  }) {
    final out = <String>[];
    for (final e in Directory(root).listSync(recursive: true)) {
      if (e is! File) continue;
      final name = e.path.toLowerCase();
      final relative = e.path
          .substring(root.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (stays(relative)) continue;
      if (!full && name.endsWith('.pdf')) continue;
      out.add(relative);
    }
    return out;
  }
}
