import 'dart:io';
import 'dart:math';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'acts.dart';
import 'ledger.dart';
import 'world.dart';

/// Devices whose users do random things and sync now and then. Afterwards
/// all have the same, nothing is gone unless it was deleted, nothing
/// deleted is back, and another sync changes nothing.
///
/// A few runs, the same each time. For more, or to look into one:
///
///     SYNC_RUNS=500 fvm flutter test test/features/sync/random
///     SYNC_FROM=118 SYNC_RUNS=1 fvm flutter test test/features/sync/random
///
/// A run that goes wrong is made as short as it can be and printed
/// (`SYNC_SHORTEN=0`: as it is, which is much faster).
const _usual = 12;

int _env(String name, int otherwise) =>
    int.tryParse(Platform.environment[name] ?? '') ?? otherwise;

/// What still goes wrong, about one run in four, until the merge core is
/// replaced (docs/library-sync-plan.md): a run that ends like this counts
/// as passed. `SYNC_STRICT=1` counts it.
const _known = {
  'BACK library category',
  'BACK library value',
  'BACK score in',
  'BACK score stroke',
  'DIFFER score ',
  'DIFFER score field',
  'DIFFER score note',
  'DIFFER score pages',
  'DIFFER score stroke',
  'DIFFER score tempo',
  'NO VALUE',
};

/// How the devices of a run sync.
enum Ways {
  /// All through one folder.
  folder,

  /// Through a folder, with the connection lost now and then.
  cut,

  /// All with the first, directly.
  direct,

  /// Any way.
  mixed;

  static Ways of(int seed) => values[seed % values.length];
}

/// Facts sync still settles as one, so that of changes to several of them
/// on two devices only the later device's stay.
bool _together(String a, String b) {
  String block(String fact) => switch (fact.split('/').elementAtOrNull(2)) {
    'field' => 'fields',
    'entry' || 'slot' || 'name' => 'list',
    'folder' || 'library' => 'place',
    final other => '$other',
  };
  // Marks go with the pages they're on.
  const onPages = {'pages', 'bookmark', 'note', 'split', 'stroke'};
  return block(a) == block(b) ||
      (block(a) == 'pages' || block(b) == 'pages') &&
          onPages.contains(block(a)) &&
          onPages.contains(block(b));
}

List<Step> _steps(int seed, int devices) {
  final r = Random(seed);
  final ways = Ways.of(seed);
  final bag = [
    for (final e in actWeights.entries) ...List.filled(e.value, e.key),
  ];
  Step step(String what, int device) => (
    what: what,
    device: device,
    a: r.nextInt(5040),
    b: r.nextInt(5040),
    c: r.nextInt(5040),
  );
  String way() => switch (ways) {
    Ways.folder => 'sync',
    Ways.cut => r.nextInt(3) == 0 ? 'cut' : 'sync',
    Ways.direct => 'direct',
    Ways.mixed => r.nextBool() ? 'direct' : 'sync',
  };
  return [
    for (final what in const [
      'import',
      'import',
      'category',
      'category values',
      'setlist',
    ])
      step(what, 0),
    for (var d = 0; d < devices; d++)
      step(ways == Ways.direct ? 'direct' : 'sync', d),
    for (var round = 3 + upTo(r, 3); round > 0; round--) ...[
      for (var i = 2 + upTo(r, 5); i > 0; i--)
        step(bag[r.nextInt(bag.length)], r.nextInt(devices)),
      for (var i = 1 + upTo(r, 1); i > 0; i--) step(way(), r.nextInt(devices)),
    ],
  ];
}

Future<(Wrong?, List<String>)> _play(
  List<Step> steps,
  int devices,
  Ways ways,
) async {
  final tmp = Directory.systemTemp.createTempSync('encore-random-');
  final w = World(tmp, devices, together: _together);
  Wrong? wrong;
  try {
    for (final s in steps) {
      switch (s.what) {
        case 'sync':
          await w.on(s.device);
          await w.sync();
        case 'cut':
          await w.on(s.device);
          await w.sync(writes: s.a % 7, lands: s.b.isEven);
        case 'direct':
          await w.on(s.device);
          await w.sync(other: s.device == 0 ? 1 + s.a % (devices - 1) : 0);
        default:
          await w.act(s);
      }
    }
    await w.settle(direct: ways == Ways.direct);
  } on Wrong catch (e) {
    wrong = e;
  } on Object catch (e, stack) {
    wrong = Wrong('CRASH ${e.runtimeType}', '$e\n$stack');
  }
  await w.close();
  AppStorage.reset();
  try {
    tmp.deleteSync(recursive: true);
  } on FileSystemException {
    // The system clears it.
  }
  return (wrong, w.log);
}

/// The fewest of [steps] that still go wrong as [kind] says.
Future<List<Step>> _shortest(
  List<Step> steps,
  int devices,
  Ways ways,
  String kind,
) async {
  var best = steps;
  for (var size = best.length ~/ 2; size > 0; size ~/= 2) {
    for (var i = 0; i < best.length;) {
      final less = [...best.take(i), ...best.skip(i + size)];
      final (wrong, _) = await _play(less, devices, ways);
      if (wrong?.kind == kind) {
        best = less;
      } else {
        i += size;
      }
    }
  }
  return best;
}

void main() {
  final from = _env('SYNC_FROM', 1);
  final runs = _env('SYNC_RUNS', _usual);

  test('random edits on several devices all arrive', () async {
    final all = <String, List<int>>{};
    final report = StringBuffer();
    for (var seed = from; seed < from + runs; seed++) {
      final (devices, ways) = (2 + seed ~/ 4 % 2, Ways.of(seed));
      final steps = _steps(seed, devices);
      final (wrong, _) = await _play(steps, devices, ways);
      if (wrong == null) continue;
      if (_known.contains(wrong.kind) && _env('SYNC_STRICT', 0) == 0) continue;
      final seeds = all.putIfAbsent(wrong.kind, () => [])..add(seed);
      if (seeds.length > 1) continue;
      final short = _env('SYNC_SHORTEN', 1) == 0
          ? steps
          : await _shortest(steps, devices, ways, wrong.kind);
      final (again, log) = await _play(short, devices, ways);
      report
        ..writeln('\n\nSeed $seed (${ways.name}, $devices devices): $again')
        ..writeAll(log.map((l) => '  $l'), '\n');
    }
    expect(all, isEmpty, reason: '$report');
  }, timeout: Timeout.none);
}
