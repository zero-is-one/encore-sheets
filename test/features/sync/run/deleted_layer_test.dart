import 'dart:ui';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/layer_moves.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/marks/piece_pages.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Markings made elsewhere on a shared layer that was deleted here.
void main() {
  late Devices d;
  setUp(() {
    d = Devices();
    SharedLayers.reset();
  });
  tearDown(() async {
    await d.close();
    SharedLayers.reset();
    ScoreInk.clearCache();
  });

  InkItem mark(double x) => InkItem(
    kind: InkKind.pen,
    layer: 0,
    color: const Color(0xFF111111),
    width: 2,
    points: [Offset(x, 0.1), Offset(x, 0.2)],
  );

  /// Device [name], with its own shared layers.
  Future<ScoreInk> on(String name) async {
    PrefsStore.save();
    await d.on(name);
    SharedLayers.reset();
    PrefsStore.load();
    return ScoreInk.of(d.lib.scores.isEmpty ? 0 : d.lib.scores.first.id);
  }

  /// Where the marks shown on page 0 start.
  List<double> shown() {
    final ink = ScoreInk.of(d.score.id);
    return [
      for (final i in ink.on(0))
        if (ink.showsLayer(i.layer)) i.points.first.dx,
    ]..sort();
  }

  test('show on a layer of the score, without those deleted', () async {
    await on('a');
    final s = await d.import();
    ScoreInk.of(s.id).add(0, mark(0.1));
    SharedLayers.all.add(AnnotationLayer('Cues'));
    await d.sync();

    await on('b');
    await d.sync();

    var ink = await on('a');
    ink.deleteLayer(SharedLayers.byId(0)!);
    expect(shown(), isEmpty);
    await d.sync();

    ink = await on('b');
    ink.add(0, mark(0.3));
    await d.sync();

    ink = await on('a');
    await d.sync();
    expect(shown(), [0.3]);
    ink = ScoreInk.of(d.score.id);
    expect(ink.ownLayers.single.name, 'Performance');
    expect(ink.on(0), hasLength(2));

    // Nothing more comes of it, and later ones go on the same layer.
    await d.sync();
    expect(shown(), [0.3]);
    ink = await on('b');
    await d.sync();
    expect(shown(), [0.1, 0.3]);
    ScoreInk.of(d.score.id).add(0, mark(0.5));
    await d.sync();
    ink = await on('a');
    await d.sync();
    expect(shown(), [0.3, 0.5]);
    ink = ScoreInk.of(d.score.id);
    expect(ink.ownLayers, hasLength(1));

    // Deleted here again: only what's newer comes back.
    ink.deleteLayer(ink.ownLayers.single);
    await d.sync();
    ink = await on('b');
    await d.sync();
    ScoreInk.of(d.score.id).add(0, mark(0.7));
    await d.sync();
    await on('a');
    await d.sync();
    expect(shown(), [0.7]);
  });

  /// How many marks show on each of the first pages of score [id].
  List<int> counts(int id) {
    final ink = ScoreInk.of(id);
    return [
      for (var p = 0; p < 3; p++)
        ink.on(p).where((i) => ink.showsLayer(i.layer)).length,
    ];
  }

  test('new ones just like a deleted one show too', () async {
    await on('a');
    final s = await d.import();
    ScoreInk.of(s.id).add(0, mark(0.1));
    SharedLayers.all.add(AnnotationLayer('Cues'));
    await d.sync();
    await on('b');
    await d.sync();

    var ink = await on('a');
    ink.deleteLayer(SharedLayers.byId(0)!);
    await d.sync();

    // Pasted on another page.
    ink = await on('b');
    ink.add(1, mark(0.1));
    await d.sync();
    await on('a');
    await d.sync();
    expect(counts(d.score.id), [0, 1, 0]);

    // And again beside the deleted one.
    ink = await on('b');
    ink.add(0, mark(0.1));
    await d.sync();
    await on('a');
    await d.sync();
    expect(counts(d.score.id), [1, 1, 0]);
  });

  test('a deleted one stays away when its piece starts elsewhere', () async {
    await on('a');
    final book = await d.import();
    final made = d.lib.addItem(book, title: 'Song', from: 1, to: 2);
    ScoreInk.of(made.id).add(0, mark(0.1));
    SharedLayers.all.add(AnnotationLayer('Cues'));
    await d.sync();
    await on('b');
    await d.sync();

    await on('a');
    ScoreInk.of(d.byTitle('Song').id).deleteLayer(SharedLayers.byId(0)!);
    await d.sync();

    // It starts a page earlier: the mark is on its second page now, and one
    // like it goes on the first.
    await on('b');
    final piece = d.byTitle('Song');
    ScoreInk.of(piece.id)
      ..remapPages(restartedOrder(3, 0, 1))
      ..add(0, mark(0.1));
    d.lib.update(
      piece.copyWith(from: 0).stamped([ScoreSection.document], DateTime.now()),
    );
    expect(counts(piece.id), [1, 1, 0]);
    await d.sync();

    await on('a');
    await d.sync();
    final here = d.byTitle('Song');
    expect(here.from, 0);
    expect(counts(here.id), [1, 0, 0]);
    expect(ScoreInk.of(here.id).on(1), hasLength(1));
  });
}
