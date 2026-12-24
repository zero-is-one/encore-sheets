import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/ensemble/shared/shared_scores.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/share/share_export.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/local/stamp_sync.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

/// A picture all in [color].
Future<Uint8List> _picture(Color color) async {
  final r = ui.PictureRecorder();
  Canvas(r).drawRect(const Rect.fromLTWH(0, 0, 20, 20), Paint()..color = color);
  final image = await r.endRecording().toImage(20, 20);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late Uint8List red;
  late Uint8List blue;

  setUpAll(() async {
    await pdfrxInitialize();
    red = await _picture(_red);
    blue = await _picture(_blue);
  });

  /// Opens the library in folder [name]: another device.
  Future<void> open(String name) async {
    AppStorage.reset();
    await AppStorage.init(
      dir: Directory('${tmp.path}/$name')..createSync(recursive: true),
    );
    await Library.load();
    ScoreInk.clearCache();
    CustomStamps.shared.reload();
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-pictures-');
    SharedLayers.reset();
    await open('a');
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    CustomStamps.shared.fromJson(const {});
    tmp.deleteSync(recursive: true);
  });

  /// The ink a stamp made from [png] places.
  InkItem placed(Uint8List png, {double height = 60}) => stampInk(
    CustomStamps.shared
        .addImage('Picture', png, 1, tint: false, height: height)
        .id,
    const Offset(0.5, 0.5),
    const Color(0xFF000000),
    0,
  ).single;

  Uint8List? drawn(InkItem i) => StampImages.shared.forId(i.text)?.png;

  /// Another device, whose own first picture is a different one.
  void otherDevice() {
    ScoreInk.clearCache();
    CustomStamps.shared
      ..fromJson(const {})
      ..addImage('Mine', blue, 1, tint: false);
  }

  Map<String, Object?> sent(Map<String, Object?> json) =>
      (jsonDecode(jsonEncode(json)) as Map).cast();

  test('a package and a layer file bring their pictures', () {
    final ink = ScoreInk.of(3)..setPage(0, [placed(red)]);
    final package = sent(ink.toPackage());
    final layer = sent(ink.exportLayer(0, 'Performance'));
    // Sent in the same words whatever this device calls the picture.
    expect(package['images'], hasLength(1));

    otherDevice();
    final got = ScoreInk.of(4)..readPackage(package);
    expect(drawn(got.on(0).single), red);
    final layered = ScoreInk.of(5)..importLayer(layer, 0);
    expect(drawn(layered.on(0).last), red);
    final back = ScoreInk.of(6)..restorePackage(package);
    expect(drawn(back.on(0).single), red);
    // Added once, and kept through a reload.
    expect(StampImages.shared.toJson()['all'], hasLength(2));
    CustomStamps.shared.reload();
    expect(drawn(got.on(0).single), red);
  });

  test('a package from before pictures were sent still reads', () {
    ScoreInk.of(4).readPackage({
      '0': [
        {
          'k': 'stamp',
          'l': 0,
          'c': 4278190080,
          'w': 60.0,
          'p': [0.5, 0.5],
          't': 'img:7',
        },
      ],
    });
    expect(ScoreInk.of(4).on(0).single.text, 'img:7');
  });

  test('a score shared while playing together shows its pictures', () {
    final ink = ScoreInk.of(3)..setPage(0, [placed(red)]);
    final package = sent(ink.toPackage());
    otherDevice();
    final store = SharedScores(name: 'player', firstId: -900);
    final session = store.begin('s', leader: 'Leader', keep: true);
    store.add(
      session,
      uid: 'u',
      key: 'k',
      hash: 'h',
      extraHash: 'x',
      meta: const {'title': 'Piece', 'pages': 1},
      ink: package,
      marks: const {},
    );
    expect(drawn(ScoreInk.of(session.entries.single.id).on(0).single), red);
  });

  test('sync names pictures by content and carries them', () async {
    final s = await Library.shared.importPdf(
      Uint8List.fromList(List.generate(500, (i) => i % 251)),
      fileName: 'Piece.pdf',
      pages: 1,
    );
    ScoreInk.of(s.id).add(0, placed(red));
    await AppStorage.flush();
    final sideA = LocalSide();
    final snapA = await sideA.snapshot();
    final files = {
      for (final f in snapA.files.values) f.hash: sideA.file(f.hash)!,
    };
    await Library.close();

    await open('b');
    CustomStamps.shared.addImage('Mine', blue, 1, tint: false);
    const newest = PlannerOptions(
      direction: SyncDirection.twoWay,
      rule: MergeRule.newest,
    );
    final sideB = LocalSide();
    final plan = await Planner(await sideB.snapshot(), snapA, newest).run();
    expect(plan.here.stamps, hasLength(1));
    await LocalApplier(
      files: (h) => files[h],
      fingerprints: sideB.fingerprints,
    ).apply(plan.here);
    ScoreInk.clearCache();
    final got = ScoreInk.of(Library.shared.scores.single.id);
    expect(drawn(got.on(0).single), red);
    // The same on both now, though each numbers it its own way.
    final again = await Planner(
      await LocalSide().snapshot(),
      snapA,
      newest,
    ).run();
    expect(again.changes, 0);
  });

  test('a backup’s pictures are read from the backup', () {
    final ink = {
      '0': [
        {'k': 'stamp', 't': placed(red).text},
      ],
    };
    final doc = CustomStamps.shared.toJson();
    final here = StampMapper().toSync(ink);
    otherDevice();
    final mapper = StampMapper(doc: doc);
    expect(mapper.toSync(ink), here);
    final back = StampMapper().toLocal(here, mapper.used)! as Map;
    final text = ((back['0'] as List).single as Map)['t'] as String;
    expect(StampImages.shared.forId(text)?.png, red);
  });

  test('a page exported first thing shows its pictures', () async {
    final doc = pw.Document()
      ..addPage(
        pw.Page(
          pageFormat: const PdfPageFormat(200, 260),
          build: (_) => pw.SizedBox(),
        ),
      );
    final s = await Library.shared.importPdf(
      await doc.save(),
      fileName: 'a.pdf',
    );
    ScoreInk.of(s.id).add(0, placed(red, height: 300));
    expect(await _redPixels(await markedPdf(s)), greaterThan(1000));
  });

  test('an export draws pressure as Variable width says', () async {
    final prefs = GeneralSettings.shared;
    final was = prefs.variableWidth;
    addTearDown(() => prefs.variableWidth = was);
    final doc = pw.Document()
      ..addPage(
        pw.Page(
          pageFormat: const PdfPageFormat(200, 260),
          build: (_) => pw.SizedBox(),
        ),
      );
    final s = await Library.shared.importPdf(
      await doc.save(),
      fileName: 'a.pdf',
    );
    ScoreInk.of(s.id).add(
      0,
      const InkItem(
        kind: InkKind.pen,
        layer: 0,
        color: _red,
        width: 60,
        points: [Offset(0.1, 0.5), Offset(0.9, 0.5)],
        pressures: [0.1, 0.1],
      ),
    );
    prefs.variableWidth = VariableWidth.off;
    final even = await _redPixels(await markedPdf(s));
    prefs.variableWidth = VariableWidth.high;
    final light = await _redPixels(await markedPdf(s));
    expect(light, lessThan(even / 2));
  });
}

/// How many pixels of [pdf]'s first page are red.
Future<int> _redPixels(Uint8List pdf) async {
  final doc = await PdfDocument.openData(pdf);
  try {
    final img = (await doc.pages.first.render(backgroundColor: 0xFFFFFFFF))!;
    final px = img.pixels;
    var n = 0;
    for (var i = 0; i < px.length; i += 4) {
      if (px[i + 2] > 180 && px[i] < 100) n++;
    }
    img.dispose();
    return n;
  } finally {
    await doc.dispose();
  }
}
