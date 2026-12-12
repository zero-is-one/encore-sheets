import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/library/pdf_pages.dart';
import '../../../../core/models/score.dart';
import '../../job/import_readers.dart';
import '../../job/import_units.dart';
import 'msb_model.dart';
import 'msb_plan.dart';

/// Where each of a song's pages (as MobileSheets numbers them, 0-based)
/// is in the score it became: [at] (null: left out), and whether the page
/// shows the file's own page ([fixed]) so marks on it still fit.
class MsLayout {
  MsLayout(this.at, this.fixed);

  /// One run of [count] pages of a file, starting at [from].
  factory MsLayout.run(int from, int count) => MsLayout([
    for (var i = 0; i < count; i++) from + i,
  ], List.filled(count, true));

  final List<int?> at;
  final List<bool> fixed;

  /// Song page [page] in the score (null: not there).
  int? operator [](int page) => page >= 0 && page < at.length ? at[page] : null;
}

/// The PDF a built song becomes, and where its pages went.
typedef MsBuiltPdf = ({Uint8List pdf, int pages, MsLayout layout, int unread});

/// Reads one of a song's files into PDF bytes (null: can't be read).
typedef MsFileReader = Future<Uint8List> Function(MsStored s);

/// Puts [plan]'s files together into one PDF: each file's pages in the
/// song's order, turned as its crops say. Files that aren't PDFs are laid
/// out as Encore imports them.
Future<MsBuiltPdf?> buildSongPdf(
  MsSong song,
  MsBuilt plan,
  MsFileReader read,
) async {
  final files = <String, Uint8List>{};
  final picks = <PagePick>[];
  final at = <int?>[];
  final fixed = <bool>[];
  var unread = 0;
  final held = {for (final (f, s) in plan.files) f.id: s};
  for (final f in songFiles(song)) {
    final s = held[f.id];
    final order = expandPageOrder(f.pageOrder);
    // Pages MobileSheets counted for this file.
    var count = order?.length ?? (f.pageCount > 0 ? f.pageCount : 0);
    Uint8List? pdf;
    if (s != null && f.password.isEmpty) {
      try {
        pdf = await _asPdf(f, await read(s));
      } on Object {
        pdf = null;
      }
    }
    if (pdf == null) {
      unread++;
      if (count == 0) count = s?.pages ?? 1;
      at.addAll(List.filled(count, null));
      fixed.addAll(List.filled(count, false));
      continue;
    }
    final total = await pdfPageCount(pdf);
    final key = 'f${f.id}';
    files[key] = pdf;
    if (f.fixedLayout) {
      final pages = order ?? [for (var i = 0; i < total; i++) i];
      for (final p in pages) {
        final songPage = at.length;
        if (p < 0 || p >= total) {
          at.add(null);
        } else {
          at.add(picks.length);
          final turn = song.crops[songPage]?.rotation ?? 0;
          picks.add((
            source: key,
            page: p + 1,
            quarterTurns: quarterTurns(turn),
          ));
        }
        fixed.add(true);
      }
    } else {
      // Laid out anew: its pages here don't match MobileSheets' ones.
      final start = picks.length;
      for (var p = 0; p < total; p++) {
        picks.add((source: key, page: p + 1, quarterTurns: 0));
      }
      if (count == 0) count = total;
      for (var i = 0; i < count; i++) {
        at.add(start + (i < total ? i : total - 1));
        fixed.add(false);
      }
    }
  }
  if (picks.isEmpty) return null;
  final pdf = await assemblePdf(
    const Score(id: -1, title: ''),
    picks,
    files: files,
  );
  return (
    pdf: pdf,
    pages: picks.length,
    layout: MsLayout(at, fixed),
    unread: unread,
  );
}

/// [bytes] of [f] as a PDF.
Future<Uint8List> _asPdf(MsFile f, Uint8List bytes) async {
  if (f.type == MsFileType.pdf) return bytes;
  final ext = switch (f.type) {
    MsFileType.text => 'txt',
    MsFileType.chordPro => 'cho',
    MsFileType.word => 'docx',
    MsFileType.abc => 'abc',
    MsFileType.tiff => 'tif',
    _ => f.name.contains('.') ? f.name.split('.').last.toLowerCase() : 'png',
  };
  final base = f.name.contains('.')
      ? f.name.substring(0, f.name.lastIndexOf('.'))
      : f.name;
  final name = '$base.$ext';
  final reads = await readUnits(
    ImportUnit(ImportKind.of(name), [XFile.fromData(bytes, name: name)]),
  );
  if (reads.length == 1) return reads.single.pdf;
  // An ABC file of several tunes: all of them, one after another.
  final parts = {for (final (i, r) in reads.indexed) 't$i': r.pdf};
  final picks = <PagePick>[
    for (final (i, r) in reads.indexed)
      for (var p = 1; p <= await pdfPageCount(r.pdf); p++)
        (source: 't$i', page: p, quarterTurns: 0),
  ];
  return assemblePdf(const Score(id: -1, title: ''), picks, files: parts);
}

/// Each page's size in points, as shown (turned), of the PDF [bytes].
Future<List<({double width, double height})>> pageSizes(Uint8List bytes) async {
  final doc = await PdfDocument.openData(bytes);
  try {
    return [for (final p in doc.pages) (width: p.width, height: p.height)];
  } finally {
    await doc.dispose();
  }
}
