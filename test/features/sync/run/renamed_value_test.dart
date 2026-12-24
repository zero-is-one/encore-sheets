import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// A value renamed on one device, whose scores and library come to another
/// apart: every value a score has is one its category lists there.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  const mine = MusicLibrary.starterUid;
  Map<String, Future<void> Function()> ways(SyncSide side) => {
    'everything': () => d.sync(),
    'all but the library': () =>
        d.sync(leftOut: [(side: side, lane: Lane.groups, uid: mine)]),
    'all but the score': () =>
        d.sync(leftOut: [(side: side, lane: Lane.details, uid: d.score.uid)]),
  };

  for (final MapEntry(key: sent, value: send) in ways(SyncSide.there).entries) {
    for (final MapEntry(key: taken, value: take) in ways(
      SyncSide.here,
    ).entries) {
      test('$sent sent, $taken taken', () async {
        await d.on('a');
        await d.import();
        final sort = d.lib.addCategory(mine, 'Instrument')!.uid;
        d.lib
          ..addCategoryValue(mine, sort, 'Piano')
          ..update(d.score.withCategory(sort, ['Piano']));
        await d.sync();
        for (final name in ['b', 'c']) {
          await d.on(name);
          await d.sync();
        }
        void check(String name) {
          final listed = d.lib.categoriesOf(mine).single.values;
          expect(listed, hasLength(1), reason: '$name $listed');
          expect(listed, containsAll(d.score.valuesIn(sort)), reason: name);
        }

        await d.on('a');
        d.lib.renameCategoryValue(mine, sort, 'Piano', 'Keys');
        await send();
        check('a');
        await d.on('b');
        for (var i = 0; i < 2; i++) {
          await take();
          check('b');
        }
        for (final name in ['a', 'b', 'c', 'a', 'b', 'c']) {
          await d.on(name);
          await d.sync();
          check(name);
        }
        for (final name in ['a', 'b', 'c']) {
          await d.on(name);
          expect((await d.sync()).report, (here: 0, there: 0, kept: 0));
          expect(d.score.valuesIn(sort), ['Keys'], reason: name);
        }
      });
    }
  }
}
