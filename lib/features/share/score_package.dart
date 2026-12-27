import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/library/library.dart';
import '../../core/library/library_import.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/models/score.dart';
import '../../core/models/setlist.dart';
import '../../core/models/setlist_rearrange.dart';
import '../../core/storage/app_storage.dart';
import '../../core/widgets/score_document.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/layers/score_layers.dart';
import '../reader/marks/bookmark_items.dart';
import '../reader/marks/button_score.dart';
import '../reader/marks/score_marks.dart';
import '../reader/marks/score_marks_json.dart';
import 'package_pieces.dart';
import 'page_choice.dart';

/// The PDF bytes of [s] as stored (no markings). An item's hold only its
/// own pages. Just [pages] when given.
Future<Uint8List> scorePdfBytes(Score s, {PageRange? pages}) async {
  if (Library.isMissing(s)) throw MissingPdfException(s);
  if (s.isItem || pages != null) {
    final doc = await openScoreDocument(s);
    // A new PDF: saving [doc] itself with fewer pages keeps them all.
    final out = await PdfDocument.createNew(sourceName: 'pages.pdf');
    try {
      final all = doc.pages;
      final (:from, :to) = clampPages(
        pages ?? (from: 0, to: all.length - 1),
        all.length,
      );
      out.pages = all.sublist(from, to + 1);
      return await out.encodePdf();
    } finally {
      await out.dispose();
      await doc.dispose();
    }
  }
  final path = Library.pathOf(s);
  if (path != null) return File(path).readAsBytes();
  final data = await rootBundle.load(Library.assetOf(s));
  return data.buffer.asUint8List();
}

/// Files for one score inside a package, under [prefix].
/// Practice notes are the player's own, so only a copy they keep
/// ([notes]) has them, not a file for someone else.
Future<void> _addScore(
  Archive a,
  Score s,
  String prefix, {
  bool notes = false,
}) async {
  final pdf = await scorePdfBytes(s);
  final meta = utf8.encode(jsonEncode(s.toJson()));
  final inked = ScoreInk.of(s.id).toShare(pages: s.isItem ? s.pages : null);
  final saved = ScoreMarks.of(s.id);
  final kept = marksToJson(saved);
  // A piece that was deleted isn't made again where this is opened.
  for (final (i, b) in (kept['bookmarks']! as List).indexed) {
    if (!hasOwnItem(saved.bookmarks[i])) (b as Map)['ownItem'] = false;
  }
  if (!notes) kept.remove('notes');
  if (s.isItem) {
    // What it keeps for pages of its book it no longer shows.
    clipMarks(kept, s.pages);
  }
  final ink = utf8.encode(jsonEncode(inked));
  final marks = utf8.encode(jsonEncode(kept));
  a
    ..addFile(ArchiveFile('${prefix}score.json', meta.length, meta))
    ..addFile(ArchiveFile('${prefix}score.pdf', pdf.length, pdf))
    ..addFile(ArchiveFile('${prefix}ink.json', ink.length, ink))
    ..addFile(ArchiveFile('${prefix}marks.json', marks.length, marks));
  final own = packPieces(s, notes: notes);
  if (own.isEmpty) return;
  final pieces = utf8.encode(jsonEncode(own));
  a.addFile(ArchiveFile('${prefix}pieces.json', pieces.length, pieces));
}

/// An Encore file: a score's PDF, details, ink and marks, and those of the
/// pieces made from its bookmarks, in one zip (`.encorescore`). [notes]: its practice notes too.
Future<Uint8List> scorePackage(Score s, {bool notes = false}) async {
  final a = Archive();
  await _addScore(a, s, '', notes: notes);
  final info = utf8.encode(jsonEncode({'format': 'encorescore', 'version': 1}));
  a.addFile(ArchiveFile('package.json', info.length, info));
  return Uint8List.fromList(ZipEncoder().encode(a));
}

/// A setlist with every score in it (`.encoresetlist`). Its program notes
/// go along; its other notes are the player's own, as practice notes are.
Future<Uint8List> setlistPackage(Setlist l) async {
  final a = Archive();
  final included = <int>{};
  for (final (i, s) in l.scores.indexed) {
    if (!included.add(s.id)) continue;
    await _addScore(a, s, 'scores/$i/');
  }
  final info = utf8.encode(
    jsonEncode({
      'format': 'encoresetlist',
      'version': 1,
      // Nor any that are in the Trash.
      'setlist': l.withoutTrashed.toJson()
        ..remove('stickies')
        ..remove('notesColor'),
      // Which of its scores are in the file: others were gone already.
      'scores': [...included],
    }),
  );
  a.addFile(ArchiveFile('package.json', info.length, info));
  return Uint8List.fromList(ZipEncoder().encode(a));
}

/// Opens a `.encorescore` or `.encoresetlist` file: its scores join the
/// library with their ink and marks (and the setlist, if any). Returns
/// the new scores. Throws a [FormatException] when it's damaged or has
/// nothing to add. All or nothing: when it fails part way, the scores
/// already added go again, so opening the file once more doesn't add them
/// twice. The same, with none returned, when [cancelled] says to stop.
/// Throws [LibraryGone] when another library takes the place of [library]
/// (without it, the one in use as this starts); that one is left alone.
Future<List<Score>> importPackage(
  Uint8List bytes, {
  bool Function()? cancelled,
  Library? library,
}) async {
  final into = library ?? Library.shared;
  final made = <int>[];
  List<Score>? added;
  try {
    added = await _importPackage(bytes, into, made, cancelled ?? () => false);
    return added ?? const [];
  } finally {
    // Once it's replaced, the files under those ids are another library's.
    if (added == null && made.isNotEmpty && !into.isReplaced) {
      into.trashScores(made);
      made.forEach(into.eraseFromTrash);
    }
  }
}

/// [importPackage], noting each new score in [ids] as soon as it's made.
/// Null when [cancelled].
Future<List<Score>?> _importPackage(
  Uint8List bytes,
  Library library,
  List<int> ids,
  bool Function() cancelled,
) async {
  final a = ZipDecoder().decodeBytes(bytes, verify: true);
  Map<String, Object?> json(String name) {
    final f = a.findFile(name);
    if (f == null) return const {};
    return (jsonDecode(utf8.decode(f.content as List<int>)) as Map).cast();
  }

  final info = json('package.json');
  // Files shared before the expiry choice was removed may still carry one.
  if (info['expires'] case final String e) {
    final at = DateTime.tryParse(e);
    if (at != null && DateTime.now().isAfter(at)) {
      throw const FormatException('This shared score has expired');
    }
  }
  final prefixes = info['format'] == 'encoresetlist'
      ? {
          for (final f in a.files)
            if (RegExp(r'^scores/\d+/').firstMatch(f.name) case final m?) m[0]!,
        }.toList()
      : [''];
  prefixes.sort((x, y) => _index(x).compareTo(_index(y)));
  // Before anything is added: a damaged file adds nothing.
  final pages = <String, int>{};
  final metas = <String, Score>{};
  for (final p in prefixes) {
    final pdf = a.findFile('${p}score.pdf');
    if (pdf == null) {
      if (p.isEmpty) continue;
      throw FormatException('No PDF in $p');
    }
    if (cancelled()) return null;
    final count = (await checkPdf(pdf.content)).pages;
    if (count == null) throw FormatException('Damaged file: ${pdf.name}');
    pages[p] = count;
    metas[p] = Score.fromJson({'id': 0, ...json('${p}score.json')});
  }
  final setlist = switch (info['setlist']) {
    final Map<Object?, Object?> l => Setlist.fromJson(l.cast()),
    _ => null,
  };
  // A setlist without scores can be shared too.
  if (pages.isEmpty && (setlist == null || setlist.scoreIds.isNotEmpty)) {
    throw const FormatException('No scores in the file');
  }
  if (setlist != null) {
    final here = {for (final m in metas.values) m.id};
    final came = [
      for (final id in setlist.scoreIds)
        if (here.contains(id)) id,
    ];
    // Each folder is named by its score's place among those that are in the
    // file: one that's missing puts the next ones out of step. Older versions
    // don't list the scores, so there the last one's loss can't be told.
    final whole =
        metas.entries.every(
          (e) => came.elementAtOrNull(_index(e.key)) == e.value.id,
        ) &&
        ((info['scores'] as List?)?.every(here.contains) ?? true);
    if (!whole) throw const FormatException('Scores missing from the file');
  }
  final added = <Score>[];
  final idMap = <int, int>{};
  // Each score's uid in the file, and its uid here.
  final uids = <String, String>{};
  final marked = <int, Map<String, Object?>>{};
  final packed = <int, Map<String, Object?>>{};
  for (final p in prefixes) {
    final pdf = a.findFile('${p}score.pdf');
    if (pdf == null) continue;
    final meta = metas[p]!;
    // Older packages stored a PDF for every occurrence in the setlist.
    if (idMap.containsKey(meta.id)) continue;
    if (cancelled()) return null;
    final made = await library.importPdf(
      Uint8List.fromList(pdf.content as List<int>),
      fileName: '${meta.title}.pdf',
      title: meta.title,
      pages: pages[p],
    );
    library.checkInUse();
    ids.add(made.id);
    final full = made.copyWith(
      composer: meta.composer,
      era: meta.era,
      tags: meta.tags,
      rating: meta.rating,
      difficulty: meta.difficulty,
      keySignature: meta.keySignature,
      seconds: meta.seconds,
    );
    library.update(full);
    idMap[meta.id] = full.id;
    uids[meta.uid] = full.uid;
    // Saves, and marks the score annotated.
    ScoreInk.of(full.id).readPackage(json('${p}ink.json'));
    final marks = json('${p}marks.json');
    if (marks.isNotEmpty) marked[full.id] = marks;
    packed[full.id] = json('${p}pieces.json');
    added.add(full);
  }
  if (cancelled()) return null;
  if (AppStorage.persistent) {
    // Once every score is here, as buttons may open one another. One that
    // isn't in the file keeps its uid, in case this library has it.
    String here(String ref) => uids[ref] ?? ref;
    final UnpackedPieces pieces = [];
    for (final MapEntry(key: id, value: marks) in marked.entries) {
      AppStorage.write('marks/$id', renameButtonScores(marks, here));
      // Something may have asked for them already (Support counts every
      // score's bookmarks): those are empty.
      ScoreMarks.forget(id);
      // Its bookmark items are the sender's: make this library's own.
      final m = ScoreMarks.of(id);
      final bookmarks = [...m.bookmarks];
      for (final b in bookmarks) {
        b.item = '';
      }
      m.changed();
      pieces.addAll(unpackPieces(bookmarks, packed[id]!));
    }
    // Then what's on the pieces, as buttons may open those, too.
    for (final (piece, own) in pieces) {
      uids.putIfAbsent(packedUid(own), () => piece.uid);
    }
    fillPieces(pieces, here);
    if (pieces.isNotEmpty) {
      for (final id in marked.keys) {
        final m = ScoreMarks.of(id);
        final marks = marksToJson(m);
        final now = renameButtonScores(marks, here);
        if (identical(now, marks)) continue;
        m
          ..copyFrom(marksFromJson(id, now))
          ..changed();
      }
    }
  }
  if (setlist case final s?) {
    // Without the scores that didn't come, and their places.
    final came = s.rearranged([
      for (final (slot, id) in s.scoreIds.indexed)
        if (idMap.containsKey(id)) slot,
    ]);
    library.saveSetlist(
      came.copyWith(
        id: 'new',
        scoreIds: [for (final id in came.scoreIds) idMap[id]!],
        // Into this device's library, not the sender's.
        library: '',
        folder: '',
        neverPlayed: true,
      ),
    );
  }
  return added;
}

int _index(String prefix) =>
    int.tryParse(RegExp(r'\d+').firstMatch(prefix)?[0] ?? '') ?? 0;
