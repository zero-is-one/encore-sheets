import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/library/library.dart';
import '../../../../core/library/library_import.dart';
import '../../../../core/library/pdf_sources.dart';
import '../../../../core/models/score.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../reader/marks/score_marks.dart';
import '../../../reader/practice/audio_library.dart';
import '../../job/import_units.dart';
import '../existing_item.dart';
import '../mobilesheets/msb_details.dart';
import '../mobilesheets/msb_marks.dart';
import '../mobilesheets/msb_model.dart';
import '../other_app.dart';
import 'fsb_file.dart';
import 'fsb_library.dart';
import 'fsb_source.dart';

/// Brings a read forScore backup into the library, score by score, then
/// its setlists and libraries. Details go through the same steps as a
/// MobileSheets import ([MsDetails]). Stops with [LibraryGone] when another
/// library takes that one's place.
class FsbImportJob {
  FsbImportJob(this.source, this.choices)
    : details = MsDetails(source.library, choices);

  final FsbSource source;
  final OtherAppChoices choices;
  final MsDetails details;
  final result = OtherAppResult();

  /// Scores made from (or found for) each PDF.
  final _parents = <FsPdf, Score>{};

  /// Unit id → the score it became.
  final _ids = <int, int>{};
  Directory? _audioDir;

  Future<OtherAppResult> run(
    void Function(OtherAppProgress p) progress,
    bool Function() cancelled,
  ) async {
    try {
      return await _run(progress, cancelled);
    } finally {
      await _deleteAudioDir();
    }
  }

  Future<OtherAppResult> _run(
    void Function(OtherAppProgress p) progress,
    bool Function() cancelled,
  ) async {
    final library = source.library;
    final units = source.units;
    result
      ..missing = source.missing
      ..note(OtherAppNote.unreadFiles, source.unread)
      ..note(OtherAppNote.locked, source.locked)
      ..note(OtherAppNote.damaged, source.index.damaged ? 1 : 0)
      ..note(OtherAppNote.markedPages, _markedPages());
    for (final (i, u) in units.indexed) {
      if (cancelled()) {
        result.cancelled = true;
        break;
      }
      if (i % LibraryTrash.songsAtOnce == 0) await library.holdIdsAhead();
      library.checkInUse();
      progress((done: i, total: units.length, name: u.title));
      if (u.existing case final had?) {
        result.duplicates++;
        _ids[u.id] = had.id;
        if (u.item == null) _parents[u.pdf] = had;
        // Already here: not added again, but what's chosen of its own
        // parts goes onto it.
        if (choices.perScore) {
          try {
            await _onExisting(u, had);
            result.addedTo++;
          } on Object catch (e) {
            debugPrint('forScore import onto ${u.title} failed: $e');
            result.note(OtherAppNote.unreadFiles);
          }
        }
        continue;
      }
      if (!choices.has(OtherAppPart.scores)) {
        if (choices.perScore) result.note(OtherAppNote.notInLibrary);
        continue;
      }
      if (choices.skipTitles.contains(u.title)) continue;
      if ((u.item, u.pdf.existing) case (_?, final book?)
          when bookChanged(
            library,
            book,
            u.pdf.pages,
            samePdf: u.pdf.samePdf,
          )) {
        // Its page numbers would name other pages of the book here.
        result.note(OtherAppNote.pagesDiffer);
        continue;
      }
      try {
        await (u.item == null ? _whole(u) : _item(u));
      } on Object catch (e) {
        debugPrint('forScore import of ${u.title} failed: $e');
        result.note(OtherAppNote.unreadFiles);
      }
    }
    library.checkInUse();
    progress((done: units.length, total: units.length, name: ''));
    library.batch(() => details.addGroups(_groups(), _ids, result));
    result.note(OtherAppNote.otherFiles, _otherFiles());
    await library.releaseIdsAhead();
    return result;
  }

  /// Whether [had] holds [pdf], still, with the pages it had when the
  /// import looked.
  bool _samePdf(FsPdf pdf, Score had) =>
      pdf.samePdf && !source.fingerprints.movedSince(had);

  /// Notes the score [u] became, as soon as it's made: a part that can't
  /// be read after that doesn't cost it its place in the setlists.
  void _made(FsUnit u, Score score) {
    _ids[u.id] = score.id;
    result.scores++;
  }

  Future<Score> _parent(FsPdf pdf, {String? title}) async {
    if (_parents[pdf] case final p?) return p;
    final bytes = await readFsbRecord(source.path, pdf.record);
    final score = await source.library.importPdf(
      bytes,
      fileName: extensionOf(pdf.file) == 'pdf' ? pdf.file : '${pdf.file}.pdf',
      title: title,
      // The backup knows the composer, or that there's none: only guessed
      // from the file's name when it says nothing of this PDF.
      composer: pdf.meta == null ? null : '',
      pages: pdf.pages,
      source: PdfSource(
        origin: PdfOrigin.otherApp,
        name: pdf.file,
        from: OtherApp.forScore.name,
      ),
    );
    source.remember(pdf, score);
    return _parents[pdf] = score;
  }

  Future<void> _whole(FsUnit u) async {
    final score = await _parent(u.pdf, title: u.title);
    source.library.checkInUse();
    _made(u, score);
    final meta = u.pdf.meta;
    if (meta == null) return;
    final song = _song(u, meta);
    final library = source.library;
    library.update(details.apply(library.byId(score.id), song));
    if (choices.has(OtherAppPart.bookmarks)) _bookmarks(u, meta, score.id);
    final (audioId, audio) = await _audio(meta, score.id);
    library.checkInUse();
    addPractice(song, score.id, audioId: audioId, audio: audio);
  }

  /// Puts the chosen parts of [u] onto [had], the library's score for it.
  /// Bookmarks only go on when [had] still has the PDF's pages.
  Future<void> _onExisting(FsUnit u, Score had) async {
    final meta = u.pdf.meta;
    if (u.item == null && meta == null) return;
    final library = source.library;
    final song = _song(u, meta);
    library.update(details.apply(library.byId(had.id), song, existing: true));
    if (u.item != null || meta == null) {
      addPractice(song, had.id, existing: true);
      return;
    }
    final pageMarks = meta.bookmarks.any((b) => !b.isRange);
    if (choices.has(OtherAppPart.bookmarks) && pageMarks) {
      if (bookChanged(
        library,
        had,
        u.pdf.pages,
        samePdf: _samePdf(u.pdf, had),
      )) {
        result.note(OtherAppNote.pagesDiffer);
      } else {
        _bookmarks(u, meta, had.id);
      }
    }
    final (audioId, audio) = await _audio(meta, had.id);
    library.checkInUse();
    addPractice(song, had.id, audioId: audioId, audio: audio, existing: true);
  }

  /// [meta]'s page bookmarks, on score [id] (ones it has aren't added
  /// again).
  void _bookmarks(FsUnit u, FsScore meta, int id) {
    final marks = ScoreMarks.of(id);
    for (final b in meta.bookmarks) {
      if (b.isRange || b.first >= u.pdf.pages) continue;
      addPageBookmark(marks, b.title.isEmpty ? u.title : b.title, b.first);
    }
    marks.changed();
  }

  Future<void> _item(FsUnit u) async {
    final b = u.item!;
    final parent = await _parent(u.pdf, title: stemOf(u.pdf.file).trim());
    source.library.checkInUse();
    final last = b.last < u.pdf.pages ? b.last : u.pdf.pages - 1;
    final mark = Bookmark(
      title: u.title,
      start: b.first,
      end: last,
      color: EncoreColors.amber,
      ownItem: true,
    );
    final marks = ScoreMarks.of(parent.id)..bookmarks.add(mark);
    marks.changed();
    final library = source.library;
    final item = library.scoreByUid(mark.item);
    if (item == null) return;
    _made(u, item);
    final song = _song(u, u.pdf.meta);
    library.update(details.apply(library.byId(item.id), song));
    addPractice(song, item.id);
  }

  /// [u]'s details in the shape [MsDetails] takes. An item has its
  /// bookmark's own details, falling back to the PDF's.
  MsSong _song(FsUnit u, FsScore? meta) {
    final b = u.item;
    String pick(String own, String? whole) =>
        own.isNotEmpty ? own : whole ?? '';
    final composer = pick(b?.composer ?? '', meta?.composer);
    final genre = pick(b?.genre ?? '', meta?.genre);
    final key = b?.key ?? meta?.key;
    final signature = pick(b?.signature ?? '', meta?.signature);
    final names = choices.names;
    return MsSong(
      id: u.id,
      title: u.title,
      keywords: pick(b?.keywords ?? '', meta?.keywords),
      stars: b == null ? meta?.rating ?? 0 : 0,
      difficulty: b == null ? meta?.difficulty ?? 0 : 0,
      tempo: b?.bpm ?? meta?.bpm,
      fields: {
        if (composer.isNotEmpty) MsField.composer: [composer],
        if (genre.isNotEmpty) MsField.genre: [genre],
        if (key != null)
          MsField.key: [
            (key.minor ? names.minorKey : names.majorKey).replaceAll(
              '{note}',
              key.note,
            ),
          ],
        if (signature.isNotEmpty) MsField.signature: [signature],
        if (meta != null && meta.labels.isNotEmpty) MsField.label: meta.labels,
      },
    );
  }

  /// The backup's setlists and libraries, by unit id.
  MsLibrary _groups() {
    final setlists = [
      for (final s in source.fs?.setlists ?? const <FsSetlist>[])
        MsGroup(s.name, [for (final e in s.entries) ?source.unitFor(e)?.id]),
    ];
    final libraries = <String, List<int>>{};
    for (final u in source.units) {
      if (u.item != null) continue;
      for (final name in u.pdf.meta?.libraries ?? const <String>[]) {
        libraries.putIfAbsent(name, () => []).add(u.id);
      }
    }
    return MsLibrary(
      setlists: setlists,
      collections: [
        for (final MapEntry(:key, :value) in libraries.entries)
          MsGroup(key, value),
      ],
    );
  }

  /// The first audio track of [meta], added to the audio library on score
  /// [id] (nulls when there's none, or audio wasn't chosen).
  Future<(String?, MsAudio?)> _audio(FsScore meta, int id) async {
    if (!choices.has(OtherAppPart.audio) || meta.tracks.isEmpty) {
      return (null, null);
    }
    if (meta.tracks.length > 1) result.note(OtherAppNote.extraAudio);
    final name = meta.tracks.first;
    if (audioOnScore(id, name.replaceAll(RegExp(r'\.[^.]+$'), ''))
        case final had?) {
      _imported.add(name);
      return (had, MsAudio(id: 0, title: name, path: name));
    }
    final record = source.documents[name];
    if (record == null) return (null, null);
    _audioDir ??= await (source.temp ?? await getTemporaryDirectory())
        .createTemp('fsb');
    // Not under its own name: the iPad may allow ones this device doesn't.
    final file = File(
      '${_audioDir!.path}${Platform.pathSeparator}'
      'track.${audioFileExtension(name)}',
    );
    await copyFsbRecord(source.path, record, file.path);
    try {
      source.library.checkInUse();
      final added = await AudioLibrary.shared.importFile(
        XFile(file.path),
        fileName: name,
        score: id,
      );
      _imported.add(name);
      return (added.id, MsAudio(id: 0, title: name, path: name));
    } finally {
      await file.delete();
    }
  }

  final _imported = <String>{};

  Future<void> _deleteAudioDir() async {
    try {
      await _audioDir?.delete(recursive: true);
    } on FileSystemException {
      // Temporary anyway.
    }
  }

  /// Records left out that aren't audio brought in or listed as a track.
  int _otherFiles() {
    final tracks = {for (final p in source.pdfs) ...?p.meta?.tracks};
    return source.documents.keys
        .where((n) => !_imported.contains(n) && !tracks.contains(n))
        .length;
  }

  int _markedPages() =>
      source.markedPages.values.fold(0, (n, pages) => n + pages.length);
}
