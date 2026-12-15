import 'dart:convert';

import 'package:encore_sheets/core/storage/backup_parts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<int> bytes(Map<String, Object?> j) => utf8.encode(jsonEncode(j));
  Object? read(List<int>? b) => b == null ? null : jsonDecode(utf8.decode(b));

  final backup = bytes({
    'language': 'fr',
    'keys': {'next': <int>[]},
    'layers': ['theirs'],
    'layersOrdered': true,
  });

  test('a backup without settings still holds the shared layers', () {
    expect(read(BackupContents.prefsFor(backup, {})), {
      'layers': ['theirs'],
      'layersOrdered': true,
    });
  });

  test('restoring without settings brings back the shared layers', () {
    final here = bytes({
      'language': 'en',
      'layers': ['mine'],
      'deletedLayers': [3],
    });
    expect(read(BackupContents.mergePrefs(here, backup, {})), {
      'language': 'en',
      'layers': ['theirs'],
      'layersOrdered': true,
    });
    // One made without any leaves this device's.
    expect(
      BackupContents.mergePrefs(here, bytes({'language': 'fr'}), {}),
      null,
    );
  });
}
