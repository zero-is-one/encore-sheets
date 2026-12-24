import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_edit.dart';
import 'package:encore_sheets/features/reader/annotation/layers/layer_moves.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

InkItem _on(int layer, [double x = 0.1]) => InkItem(
  kind: InkKind.pen,
  layer: layer,
  color: const Color(0xFF111111),
  width: 2,
  points: [Offset(x, 0.1), Offset(x, 0.2)],
);

void main() {
  late Directory tmp;
  late AnnotationLayer teacher;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-layers-');
    await AppStorage.init(dir: tmp);
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    SharedLayers.reset();
    teacher = AnnotationLayer('Teacher', id: 2);
    SharedLayers.all.add(teacher);
  });
  tearDown(() async {
    await AppStorage.flush();
    AppStorage.reset();
    SharedLayers.reset();
    ScoreInk.clearCache();
    tmp.deleteSync(recursive: true);
  });

  /// Saves everything and forgets what's loaded.
  Future<void> reopen() async {
    await AppStorage.flush();
    ScoreInk.clearCache();
  }

  /// Every mark of score [id] that shows.
  int shown(int id) {
    final ink = ScoreInk.of(id);
    return ink.pages.values.fold(0, (n, l) => n + ink.drawOrder(l).length);
  }

  test('a note being typed is not doubled as its layer moves', () {
    final note = InkItem(
      kind: InkKind.text,
      layer: teacher.id,
      color: const Color(0xFF111111),
      width: 18,
      points: const [Offset(0.1, 0.1)],
      text: 'Breathe',
    );
    // On the score whose layer list is open, and on another.
    final sessions = [
      for (final id in [3, 4])
        AnnotationSession()..ink = (ScoreInk.of(id)..add(0, note)),
    ];
    addTearDown(() {
      for (final s in sessions) {
        s.dispose();
      }
    });
    var typed = 'Breathe';
    void type() {
      typed += '!';
      for (final s in sessions) {
        final ink = s.ink!;
        s.startText(TextEdit.open(ink, 0, ink.on(0).single));
        s.textEdit!.controller.text = typed;
      }
    }

    void finished() {
      for (final s in sessions) {
        s.finishText(select: false);
        expect([for (final i in s.ink!.on(0)) i.text], [typed]);
        expect(s.ink!.drawOrder(s.ink!.on(0)), hasLength(1));
      }
    }

    final ink = ScoreInk.of(3);
    type();
    final own = ink.placeLayer(teacher, own: true, at: 0);
    finished();
    type();
    own.undo();
    finished();

    // The other way round: this score's own to every score.
    SharedLayers.all.remove(teacher);
    ScoreInk.of(4).pages.clear();
    sessions.removeLast().dispose();
    ink.addOwnLayer(teacher);
    type();
    final shared = ink.placeLayer(teacher, own: false, at: 0);
    finished();
    type();
    shared.undo();
    finished();
  });

  test('a note being typed on a deleted layer goes on one that’s left', () {
    final ink = ScoreInk.of(3);
    final note = TextEdit.create(
      ink,
      0,
      const InkItem(
        kind: InkKind.text,
        layer: 2,
        color: Color(0xFF111111),
        width: 14,
        points: [Offset(0.5, 0.5)],
      ),
    )..controller.text = 'Slower';
    final session = AnnotationSession()
      ..ink = ink
      ..textEdit = note;
    ink.deleteLayer(teacher);
    AnnotationSession.layersChanged();
    note.commit();
    expect(ink.on(0).single.layer, 0);
    expect(shown(3), 1);
    session.dispose();
    note.dispose();
  });

  test('a score’s own layers are saved with it', () async {
    final l = ScoreInk.of(3).addLayer(own: true)..name = 'Anna';
    ScoreInk.of(3)
      ..add(1, _on(l.id))
      ..saveLayers();
    await reopen();
    final ink = ScoreInk.of(3);
    expect(ink.ownLayers.single.name, 'Anna');
    expect(ink.ownLayers.single.id, l.id);
    expect(shown(3), 1);
    expect(ScoreInk.of(4).ownLayers, isEmpty);
    expect(AppStorage.readInkLayers(3), hasLength(1));
    expect(AppStorage.readInkLayers(4), isNull);
  });

  test('to This score: other scores with ink keep a copy', () async {
    ScoreInk.of(3).add(0, _on(2));
    ScoreInk.of(4)
      ..add(0, _on(2))
      ..add(3, _on(2))
      ..add(3, _on(0));
    ScoreInk.of(5).add(0, _on(0));
    // Neither loaded nor waiting to be saved: found on disk.
    await reopen();

    final ink = ScoreInk.of(3);
    SharedLayers.chosen = 2;
    final done = ink.placeLayer(teacher, own: true, at: 0);
    expect(done.copies, 1);
    expect(ink.activeLayer, done.layer);
    expect(SharedLayers.byId(2), isNull);
    await reopen();
    expect([shown(3), shown(4), shown(5)], [1, 3, 1]);
    final (a, b) = (ScoreInk.of(3), ScoreInk.of(4));
    expect(a.ownLayers.single.name, 'Teacher');
    expect(b.ownLayers.single.name, 'Teacher');
    expect(ScoreInk.of(5).ownLayers, isEmpty);
    // Each has an id of its own, not the shared layer's.
    expect({a.ownLayers.single.id, b.ownLayers.single.id, 2}, hasLength(3));

    // Ink drawn on a copy before the undo comes back with the rest.
    b.add(0, _on(b.ownLayers.single.id, 0.5));
    done.undo();
    await reopen();
    expect([for (final l in SharedLayers.all) l.id], [0, 2]);
    expect(ScoreInk.of(3).ownLayers, isEmpty);
    expect(ScoreInk.of(4).ownLayers, isEmpty);
    expect(ScoreInk.of(4).on(0).every((i) => i.layer == 2), isTrue);
    expect([shown(3), shown(4), shown(5)], [1, 4, 1]);
  });

  test('undoing a stroke after the move keeps to the new layer', () {
    final ink = ScoreInk.of(3)
      ..add(0, _on(2))
      ..setPage(0, const []);
    ink
      ..placeLayer(teacher, own: true, at: 0)
      ..undo();
    expect(shown(3), 1);
  });

  test('to Every score: in all of them, its ink where it was', () async {
    final ink = ScoreInk.of(3);
    final anna = ink.addLayer(own: true);
    ink.add(0, _on(anna.id));
    final done = ink.placeLayer(anna, own: false, at: 0);
    await reopen();
    expect(ScoreInk.of(3).ownLayers, isEmpty);
    expect(SharedLayers.all.first, anna);
    expect(ScoreInk.of(4).layers, contains(anna));
    expect([shown(3), shown(4)], [1, 0]);

    // Drawn on elsewhere, then undone: that ink isn't lost either.
    ScoreInk.of(4).add(0, _on(anna.id));
    done.undo();
    await reopen();
    expect(SharedLayers.byId(anna.id), isNull);
    expect(ScoreInk.of(3).ownLayers.single.id, anna.id);
    expect([shown(3), shown(4)], [1, 1]);
  });

  test('deleting a score’s layer leaves the others; undo restores', () {
    final ink = ScoreInk.of(3);
    final anna = ink.addLayer(own: true);
    ink.add(0, _on(anna.id));
    final undo = ink.deleteLayer(anna)!;
    expect(shown(3), 0);
    expect(SharedLayers.all, hasLength(2));
    expect(ink.activeLayer.name, 'Performance');
    undo();
    expect(shown(3), 1);
    expect(ink.activeLayer, anna);
  });

  test('the last layer can’t be deleted', () {
    final ink = ScoreInk.of(3);
    expect(ink.deleteLayer(teacher), isNotNull);
    expect(ink.deleteLayer(SharedLayers.all.single), isNull);
  });

  test('a duplicate stays in its group, with the ink', () {
    final ink = ScoreInk.of(3);
    final anna = ink.addLayer(own: true);
    ink
      ..add(0, _on(anna.id))
      ..duplicateLayer(anna)
      ..duplicateLayer(teacher);
    expect(ink.ownLayers, hasLength(2));
    expect(SharedLayers.all, hasLength(3));
    expect(shown(3), 2);
  });

  test('reordering older layers gives the moved one its place; undo', () {
    for (final l in SharedLayers.all) {
      l.blended = true;
    }
    final ink = ScoreInk.of(3);
    final items = [_on(2), _on(0), _on(2)];
    expect(ink.drawOrder(items), [0, 1, 2]);
    final done = ink.placeLayer(teacher, own: false, at: 0);
    expect(ink.drawOrder(items), [1, 0, 2]);
    done.undo();
    expect([for (final l in SharedLayers.all) l.id], [0, 2]);
    expect(ink.drawOrder(items), [0, 1, 2]);
  });

  test('a deleted layer is not shared, but kept for undo and versions', () {
    final ink = ScoreInk.of(3);
    final anna = ink.addLayer(own: true);
    ink
      ..add(0, _on(anna.id))
      ..add(0, _on(teacher.id))
      ..add(0, _on(0));
    // Hidden is not deleted.
    SharedLayers.byId(0)!.visible = false;
    final undo = [ink.deleteLayer(anna)!, ink.deleteLayer(teacher)!];
    List<Object?> layersOf(Map<String, Object?> json) => [
      for (final i in json['0']! as List) (i as Map)['l'],
    ];
    expect(layersOf(ink.toShare()), [0]);
    expect(layersOf(ink.toPackage()), [anna.id, teacher.id, 0]);
    for (final u in undo.reversed) {
      u();
    }
    expect(layersOf(ink.toShare()), [anna.id, teacher.id, 0]);
  });

  test('ink copied to another score gets its own layers', () {
    final ink = ScoreInk.of(3);
    final anna = ink.addLayer(own: true);
    ink
      ..add(0, _on(anna.id))
      ..add(2, _on(teacher.id))
      ..add(2, _on(0));
    final package = ink.toPackage();

    // Opened where Teacher isn't a shared layer, and 2 is another one.
    SharedLayers.all
      ..remove(teacher)
      ..add(AnnotationLayer('Fingering', id: 2, visible: false));
    ScoreInk.of(4).readPackage(package);
    final got = ScoreInk.of(4);
    expect([for (final l in got.ownLayers) l.name], [anna.name, 'Teacher']);
    expect(got.ownLayers.first.id, isNot(anna.id));
    expect(shown(4), 3);
    expect(got.on(2).last.layer, 0);
  });
}
