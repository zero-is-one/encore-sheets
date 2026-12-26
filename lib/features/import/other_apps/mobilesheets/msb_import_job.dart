import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../../../core/library/library.dart';
import '../../../../core/library/library_import.dart';
import '../../../../core/library/pdf_sources.dart';
import '../../../../core/models/score.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../reader/annotation/stamps/custom_stamps.dart';
import '../../../reader/annotation/stamps/stamp_images.dart';
import '../../../reader/marks/score_marks.dart';
import '../../../reader/practice/audio_library.dart';
import '../../job/import_fingerprints.dart';
import '../../job/import_units.dart';
import '../other_app.dart';
import 'msb_details.dart';
import 'msb_file.dart';
import 'msb_ink.dart';
import 'msb_ink_convert.dart';
import 'msb_marks.dart';
import 'msb_model.dart';
import 'msb_pages.dart';
import 'msb_plan.dart';
import 'msb_source.dart';

/// Brings a read MobileSheets backup into the library, song by song. Stops
/// with [LibraryGone] when another library takes that one's place.
class MsbImportJob {
  MsbImportJob(this.source, this.choices)
    : details = MsDetails(source.library, choices);

  final MsbSource source;
  final OtherAppChoices choices;
  final MsDetails details;
  final result = OtherAppResult();

  /// Scores made from shared PDFs, by SHA-1, with their page sizes.
  final _parents = <String, (Score, List<({double width, double height})>)>{};
  final _images = <String, MsImageStamp?>{};

  Future<OtherAppResult> run(
    void Function(OtherAppProgress p) progress,
    bool Function() cancelled,
  ) async {
    final library = source.library;
    final songs = [
      for (final s in source.ms.songs)
        if (source.plans[s.id] is! MsMissing) s,
    ];
    result.missing = source.ms.songs.length - songs.length;
    final scores = <int, int>{};
    for (final (i, song) in songs.indexed) {
      if (cancelled()) {
        result.cancelled = true;
        break;
      }
      if (i % LibraryTrash.songsAtOnce == 0) await library.holdIdsAhead();
      library.checkInUse();
      progress((done: i, total: songs.length, name: song.title));
      if (source.duplicates[song.id] case final had?) {
        // Already here: not added again, but what's chosen of the song's
        // own parts goes onto it.
        result.duplicates++;
        scores[song.id] = had.id;
        source.rememberFound(song, had);
        if (choices.perScore) {
          try {
            await _onExisting(song, had);
            result.addedTo++;
          } on Object catch (e) {
            debugPrint('MobileSheets import onto ${song.title} failed: $e');
            result.note(OtherAppNote.unreadFiles);
          }
        }
        continue;
      }
      if (!choices.has(OtherAppPart.scores)) {
        if (choices.perScore) result.note(OtherAppNote.notInLibrary);
        continue;
      }
      if (choices.skipTitles.contains(song.title.trim())) continue;
      if (source.inChangedBook(source.plans[song.id])) {
        // Its page numbers would name other pages of the book here.
        result.note(OtherAppNote.pagesDiffer);
        continue;
      }
      try {
        await _song(song, scores);
      } on Object catch (e) {
        debugPrint('MobileSheets import of ${song.title} failed: $e');
        result.note(OtherAppNote.unreadFiles);
      }
    }
    library.checkInUse();
    progress((done: songs.length, total: songs.length, name: ''));
    library.batch(() => details.addGroups(source.ms, scores, result));
    await library.releaseIdsAhead();
    return result;
  }

  /// Imports [song], if there's anything to import, and notes its score in
  /// [scores] as soon as it's made: a part that can't be read after that
  /// doesn't cost the song its place in the setlists.
  Future<void> _song(MsSong song, Map<int, int> scores) async {
    final target = await _score(song);
    source.library.checkInUse();
    if (target == null) return;
    scores[song.id] = target.scoreId;
    result.scores++;
    final library = source.library;
    library.update(details.apply(library.byId(target.scoreId), song));
    addSongMarks(song, target, bookmarks: choices.has(OtherAppPart.bookmarks));
    if (choices.has(OtherAppPart.markings)) {
      addSongInk(
        readMarks(source.db, song.id),
        song,
        target,
        result,
        imageStamp: _imageStamp,
      );
    }
    String? audioId;
    MsAudio? audio;
    if (choices.has(OtherAppPart.audio)) {
      (audioId, audio) = await _audio(song, target.scoreId);
      library.checkInUse();
    }
    addPractice(song, target.scoreId, audioId: audioId, audio: audio);
    if (song.midi.isNotEmpty) result.note(OtherAppNote.midi);
    if (song.notes.isNotEmpty) result.note(OtherAppNote.notes);
  }

  /// Puts the chosen parts of [song] onto [had], the library's score for
  /// it. Markings, bookmarks and crops only go on when [had] still has
  /// the backup's pages.
  Future<void> _onExisting(MsSong song, Score had) async {
    final library = source.library;
    library.update(details.apply(library.byId(had.id), song, existing: true));
    final marks = choices.has(OtherAppPart.markings)
        ? readMarks(source.db, song.id)
        : null;
    final bookmarks = choices.has(OtherAppPart.bookmarks);
    final chosen =
        (marks?.marks.isNotEmpty ?? false) ||
        (bookmarks && (song.bookmarks.isNotEmpty || song.links.isNotEmpty));
    if (chosen || song.crops.isNotEmpty) {
      final target = await _existingTarget(song, had.id);
      library.checkInUse();
      if (target == null || source.pagesChanged(source.plans[song.id], had)) {
        // Pages changed since (or the backup's can't be read): rather
        // than draw on the wrong pages, leave them out.
        if (chosen) result.note(OtherAppNote.pagesDiffer);
      } else {
        addSongMarks(song, target, bookmarks: bookmarks);
        if (marks != null) {
          addSongInk(marks, song, target, result, imageStamp: _imageStamp);
        }
      }
    }
    String? audioId;
    MsAudio? audio;
    if (choices.has(OtherAppPart.audio)) {
      (audioId, audio) = await _audio(song, had.id);
      library.checkInUse();
    }
    addPractice(song, had.id, audioId: audioId, audio: audio, existing: true);
  }

  /// [song]'s pages as they'd be laid out on score [id] (one the library
  /// already has): null when the score's pages differ.
  Future<MsTarget?> _existingTarget(MsSong song, int id) async {
    final pages = source.library.byId(id).pages;
    switch (source.plans[song.id]) {
      case MsWhole(:final stored):
        if (stored.pages != pages) return null;
        return (
          scoreId: id,
          layout: MsLayout.run(0, pages),
          sizes: await _sizesOf(stored),
        );
      case MsItem(:final stored, :final from, :final to):
        if (to - from + 1 != pages) return null;
        final sizes = await _sizesOf(stored);
        if (sizes.length <= to) return null;
        return (
          scoreId: id,
          layout: MsLayout.run(0, pages),
          sizes: sizes.sublist(from, to + 1),
        );
      case final MsBuilt plan:
        final built = await buildSongPdf(
          song,
          plan,
          (s) => readMsbBlob(source.path, s.blob),
        );
        if (built.pages != pages) return null;
        return (
          scoreId: id,
          layout: built.layout,
          sizes: await markSizes(built),
        );
      case MsMissing() || null:
        return null;
    }
  }

  final _sizes = <String, List<({double width, double height})>>{};

  /// Page sizes of the stored PDF [s], read once.
  Future<List<({double width, double height})>> _sizesOf(MsStored s) async =>
      _sizes[s.sha] ??= await pageSizes(await readMsbBlob(source.path, s.blob));

  /// Makes [song]'s score: the PDF as it is, an item of a shared PDF, or
  /// a PDF put together from its files.
  Future<MsTarget?> _score(MsSong song) async {
    final library = source.library;
    final locked = songFiles(song).where((f) => f.password.isNotEmpty).length;
    result.note(OtherAppNote.locked, locked);
    switch (source.plans[song.id]) {
      case MsWhole(:final file, :final stored):
        final bytes = await readMsbBlob(source.path, stored.blob);
        final score = await library.importPdf(
          bytes,
          fileName: file.name,
          // Not guessed from the file's name: the backup's own, or none.
          composer: '',
          pages: stored.pages,
          source: PdfSource(
            origin: PdfOrigin.otherApp,
            name: file.name,
            from: OtherApp.mobileSheets.name,
          ),
        );
        source.fingerprints.remember(stored.sha, score);
        return (
          scoreId: score.id,
          layout: MsLayout.run(0, stored.pages),
          sizes: await pageSizes(bytes),
        );
      case MsItem(:final file, :final stored, :final from, :final to):
        final (parent, sizes) = await _parent(file, stored);
        library.checkInUse();
        if (source.inChangedBook(source.plans[song.id])) {
          result.note(OtherAppNote.pagesDiffer);
          return null;
        }
        final marks = ScoreMarks.of(parent.id);
        final b = Bookmark(
          title: MsbSource.itemTitle(song, file),
          start: from,
          end: to,
          color: EncoreColors.amber,
          ownItem: true,
        );
        marks.bookmarks.add(b);
        marks.changed();
        final item = library.scoreByUid(b.item);
        if (item == null) return null;
        return (
          scoreId: item.id,
          layout: MsLayout.run(0, to - from + 1),
          sizes: sizes.sublist(from, to + 1),
        );
      case final MsBuilt plan:
        final built = await buildSongPdf(
          song,
          plan,
          (s) => readMsbBlob(source.path, s.blob),
        );
        result
          ..note(OtherAppNote.locked, built.locked)
          ..note(
            OtherAppNote.unreadFiles,
            built.unread - built.locked - locked,
          );
        if (built.pages == 0) return null;
        final score = await library.importPdf(
          built.pdf,
          fileName: '${song.title}.pdf',
          title: song.title,
          composer: '',
          pages: built.pages,
          source: PdfSource(
            origin: PdfOrigin.otherApp,
            from: OtherApp.mobileSheets.name,
          ),
        );
        final made = await ImportFingerprints.ofAsync([built.pdf]);
        library.checkInUse();
        source.rememberBuilt(song, plan, score, made: made);
        return (
          scoreId: score.id,
          layout: built.layout,
          sizes: await markSizes(built),
        );
      case MsMissing() || null:
        return null;
    }
  }

  /// The score for a PDF several songs share: one the library has, or
  /// made now (once).
  Future<(Score, List<({double width, double height})>)> _parent(
    MsFile file,
    MsStored stored,
  ) async {
    if (_parents[stored.sha] case final p?) return p;
    final bytes = await readMsbBlob(source.path, stored.blob);
    var parent = source.existing[stored.sha];
    if (parent == null) {
      parent = await source.library.importPdf(
        bytes,
        fileName: file.name,
        title: stemOf(file.name).trim(),
        // The backup has none for the book itself; its pieces would all
        // take one guessed from the file's name.
        composer: '',
        pages: stored.pages,
        source: PdfSource(
          origin: PdfOrigin.otherApp,
          name: file.name,
          from: OtherApp.mobileSheets.name,
        ),
      );
      source.fingerprints.remember(stored.sha, parent);
    }
    return _parents[stored.sha] = (parent, await pageSizes(bytes));
  }

  /// [song]'s first audio track, added to the audio library on score
  /// [id] (nulls when there's none in the backup). A track of the same
  /// name already on the score isn't added again.
  Future<(String?, MsAudio?)> _audio(MsSong song, int id) async {
    if (song.audio.isEmpty) return (null, null);
    if (song.audio.length > 1) result.note(OtherAppNote.extraAudio);
    final a = song.audio.first;
    final named = a.title.isNotEmpty
        ? a.title
        : a.name.replaceAll(RegExp(r'\.[^.]+$'), '');
    if (audioOnScore(id, named) case final had?) return (had, a);
    final blob = source.index.audio[a.id];
    if (blob == null) return (null, null);
    // Not under its own name: the other device may allow ones this doesn't.
    final file = File(
      '${source.temp.path}${Platform.pathSeparator}'
      'track.${audioFileExtension(a.name)}',
    );
    await copyMsbBlob(source.path, blob, file.path);
    try {
      source.library.checkInUse();
      final added = await AudioLibrary.shared.importFile(
        XFile(file.path),
        fileName: a.name,
        score: id,
      );
      if (a.title.isNotEmpty) AudioLibrary.shared.rename(added.id, a.title);
      return (added.id, a);
    } finally {
      await file.delete();
    }
  }

  /// A custom stamp picture, added to the user's stamps the first time.
  MsImageStamp? _imageStamp(MsStamp s) {
    final name = s.file.split(RegExp(r'[/\\]')).last;
    return _images.putIfAbsent(name, () {
      final blob = source.index.stamps[name];
      if (blob == null || name.toLowerCase().endsWith('.svg')) return null;
      final f = File(source.path).openSync();
      try {
        f.setPositionSync(blob.offset);
        final image = img.decodeImage(f.readSync(blob.length));
        if (image == null || image.height == 0) return null;
        final picture = StampImage(
          img.encodePng(image),
          image.width / image.height,
          tint: s.color != null,
        );
        // From an earlier import: the same picture, so its marks match.
        final id =
            StampImages.shared.idOf(picture.carriedId) ??
            CustomStamps.shared
                .addImage(
                  name.replaceAll(RegExp(r'\.\w+$'), ''),
                  picture.png,
                  picture.aspect,
                  tint: picture.tint,
                )
                .items
                .first
                .text;
        return (id: id, height: image.height.toDouble());
      } on Object {
        return null;
      } finally {
        f.closeSync();
      }
    });
  }
}
