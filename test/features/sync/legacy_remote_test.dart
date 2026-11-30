import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/sync/legacy_remote.dart';
import 'package:encore_sheets/features/sync/library_merge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an old whole-library zip reads as a manifest with matching uids', () {
    final libJson = {
      'scores': [
        {
          'id': 4,
          'title': 'Prelude',
          'addedAt': '2026-03-01T09:00:00.000',
          'file': 'scores/4.pdf',
        },
      ],
      'setlists': [
        {
          'id': 'set9',
          'name': 'Recital',
          'scoreIds': [4],
        },
      ],
    };
    final a = Archive();
    void add(String name, List<int> bytes) =>
        a.addFile(ArchiveFile(name, bytes.length, bytes));
    add('library.json', utf8.encode(jsonEncode(libJson)));
    add('scores/4.pdf', utf8.encode('the pdf'));
    add('marks/4.json', utf8.encode(jsonEncode({'bookmarks': <Object>[]})));
    final zip = Uint8List.fromList(ZipEncoder().encode(a));
    final uploaded = DateTime.utc(2026, 4);

    final legacy = legacyManifest(zip, uploaded);
    // This device's own copy of the same library gives the same uids.
    final here = Library.fromJson(libJson);
    final uid = here.scores.single.uid;
    final item = legacy.manifest.scores[uid]!;
    expect(item.updatedAt, uploaded);
    expect(item.data['title'], 'Prelude');
    expect(item.data['marks'], {'bookmarks': <Object>[]});
    expect(utf8.decode(legacy.pdfs[uid]!), 'the pdf');
    final set = legacy.manifest.setlists[here.setlists.single.uid]!;
    expect(set.data['scores'], [uid]);
  });

  test('a zip without a library is refused', () {
    final zip = Uint8List.fromList(ZipEncoder().encode(Archive()));
    expect(
      () => legacyManifest(zip, DateTime.utc(2026)),
      throwsA(isA<FormatException>()),
    );
    // (WebDav then starts the folder afresh.)
    expect(SyncManifest().scores, isEmpty);
  });
}
