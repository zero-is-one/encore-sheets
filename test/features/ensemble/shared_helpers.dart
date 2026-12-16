import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/ensemble/shared/shared_scores.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter/painting.dart';

late Directory _dir;

/// A library in a folder of its own. Leader and players are in one process,
/// so it's everyone's: a test takes a score out where a player lacks it.
Future<void> openLibrary() async {
  _dir = await Directory.systemTemp.createTemp('encore-ensemble-');
  forgetLoaded();
  await AppStorage.init(dir: _dir);
  await Library.load();
}

Future<void> closeLibrary() async {
  await AppStorage.flush();
  await Library.close();
  AppStorage.reset();
  await _dir.delete(recursive: true);
}

/// Bytes no other score has. (Nothing here draws them.)
Uint8List pdfOf(int size, int seed) {
  final r = Random(seed);
  return Uint8List.fromList([for (var i = 0; i < size; i++) r.nextInt(256)]);
}

/// Adds a score with a PDF of [size] bytes; the same [seed] makes the same
/// PDF.
Score addScore(String title, {int size = 5000, int? seed, int pages = 4}) {
  final library = Library.shared;
  final id = library.nextScoreId;
  final file = 'scores/$id.pdf';
  AppStorage.file(file)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(pdfOf(size, seed ?? id));
  library.add(Score(id: id, title: title, pages: pages, file: file));
  return library.byId(id);
}

/// Another tablet's shared scores (both write in one folder here).
SharedScores storeOf(String name, int firstId) =>
    SharedScores(name: name, firstId: firstId);

Uint8List bytesOf(Score s) => File(Library.pathOf(s)!).readAsBytesSync();

/// Draws a line on page 2 of [s], at [y] down it and on [layer].
void draw(Score s, {int layer = 0, double y = 0.5}) => ScoreInk.of(s.id).add(
  1,
  InkItem(
    kind: InkKind.pen,
    layer: layer,
    color: const Color(0xFFCC0000),
    width: 2,
    points: [Offset(0.2, y), Offset(0.8, y)],
  ),
);

JumpLink someLink([String label = 'D.C.']) =>
    JumpLink(label: label, from: 3, at: const Offset(0.7, 0.9), to: 0);

/// Forgets what's loaded, as when the app starts again.
void forgetLoaded() {
  ScoreInk.clearCache();
  ScoreMarks.clearCache();
}
