import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:encore_sheets/core/pdf/page_renders.dart';
import 'package:flutter/foundation.dart';
import 'package:pdf/widgets.dart' as pdf;
import 'package:pdfrx/pdfrx.dart';

/// Reuse a rasterized bundled page to exercise long-document random access
/// without shipping or accessing anyone's scanned sheet music.
Future<void> profileScan(PdfDocument original) async {
  final raster = await original.pages.first.renderForDisplay(
    fullWidth: 1600,
    fullHeight: 2200,
  );
  if (raster == null) throw StateError('No scan source');
  final png = await raster.toByteData(format: ImageByteFormat.png);
  raster.dispose();
  final scan = pdf.MemoryImage(png!.buffer.asUint8List());
  final file = pdf.Document();
  for (var i = 0; i < 500; i++) {
    file.addPage(pdf.Page(build: (_) => pdf.Image(scan)));
  }
  final doc = await PdfDocument.openData(await file.save());
  final renders = PageRenders.shared;
  final times = <int>[];
  try {
    for (var i = 0; i < 30; i++) {
      final page = 1 + (i * 499 ~/ 29);
      final key = (document: doc, page: page, width: i.isEven ? 1600 : 2400);
      final done = Completer<void>();
      final timer = Stopwatch()..start();
      final sub = renders.watch(key, PageRenderDemand.visible, (image) {
        final width = image.width;
        image.dispose();
        renders.giveBack((document: doc, page: page, width: width));
        times.add(timer.elapsedMilliseconds);
        done.complete();
      }, onFailure: () => done.completeError(StateError('Scan page $page')));
      try {
        await done.future.timeout(const Duration(seconds: 15));
      } finally {
        sub.release();
      }
    }
    times.sort();
    debugPrint(
      'EncoreProfile scan500 sampled=${times.length} median ms=${times[14]} p95 ms=${times[28]} rss=${ProcessInfo.currentRss}',
    );
  } finally {
    await doc.dispose();
  }
}
