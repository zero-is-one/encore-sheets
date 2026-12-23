import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// The same PDF imported on two devices, which a sync pairs.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  /// An import made [days] ago.
  Future<Score> imported(int days) async {
    final s = await d.import();
    final at = DateTime.now().subtract(Duration(days: days));
    d.lib.putSyncedScore(
      s.copyWith(updatedAt: at, edited: {for (final e in s.edited.keys) e: at}),
    );
    d.lib.syncApplied();
    return d.lib.byId(s.id);
  }

  Future<void> drawOn(Score s) async {
    AppStorage.write('ink/${s.id}', {
      '0': [
        {
          'k': 'pen',
          'l': 0,
          'c': 4278190080,
          'w': 2.0,
          'p': [0.1, 0.1, 0.2, 0.2],
        },
      ],
    });
    await AppStorage.flush();
  }

  test('what was entered wins over a later import never edited', () async {
    await d.on('a');
    final s = await imported(9);
    await drawOn(s);
    d.lib.updateAll([d.lib.byId(s.id).copyWith(composer: 'Bach', rating: 4)]);
    // Entered well before the other import.
    final edited = d.lib.byId(s.id);
    final then = DateTime.now().subtract(const Duration(days: 5));
    d.lib.putSyncedScore(
      edited.copyWith(
        edited: {
          for (final e in edited.edited.entries)
            e.key: e.value.isAfter(then) ? then : e.value,
        },
      ),
    );
    d.lib.syncApplied();
    await d.sync();

    await d.on('b');
    await imported(1);
    await d.sync();
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      expect(d.score.composer, 'Bach', reason: name);
      expect(d.score.rating, 4, reason: name);
      final ink = AppStorage.read('ink/${d.score.id}')!;
      expect(ink['0'], hasLength(1), reason: name);
      expect(ink['layers'], isNull, reason: name);
    }
  });

  test('edited on both, the newer details win', () async {
    await d.on('a');
    final s = await imported(9);
    d.lib.update(s.copyWith(composer: 'Bach'));
    await d.sync();
    await d.on('b');
    final other = await imported(5);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    d.lib.update(other.copyWith(composer: 'Handel'));
    await d.sync();
    expect(d.score.composer, 'Handel');
  });
}
