import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../core/library/library.dart';
import 'library_merge.dart';
import 'sync_library.dart';
import 'sync_state.dart';

/// A folder synced by an older version: the whole library in one zip
/// (`encore-library.zip`), read as a manifest. Its items get the same
/// uids this device gave its own copies (see `legacyScoreUid`), so a
/// library that used to sync through the folder merges without doubling.
/// Every item counts as edited at [uploaded], when the zip was sent.
({SyncManifest manifest, Map<String, Uint8List> pdfs}) legacyManifest(
  Uint8List zip,
  DateTime uploaded,
) {
  final a = ZipDecoder().decodeBytes(zip);
  Map<String, Object?>? json(String name) {
    final f = a.findFile(name);
    if (f == null) return null;
    return (jsonDecode(utf8.decode(f.content as List<int>)) as Map).cast();
  }

  final libJson = json('library.json');
  if (libJson == null) {
    throw const FormatException('The old sync file holds no library');
  }
  final lib = Library.fromJson(libJson);
  final pdfs = <String, Uint8List>{};
  final manifest = manifestOf(
    lib,
    marks: (id) => json('marks/$id.json') ?? const {},
    pdf: (s) {
      final f = s.file == null ? null : a.findFile(s.file!);
      if (f == null) return null;
      final bytes = Uint8List.fromList(f.content as List<int>);
      pdfs[s.uid] = bytes;
      return SyncState.hashOf(bytes);
    },
    legacyTime: uploaded,
  );
  return (manifest: manifest, pdfs: pdfs);
}
