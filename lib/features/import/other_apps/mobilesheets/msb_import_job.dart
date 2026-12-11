import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../../../core/library/library.dart';
import '../../../../core/library/library_import.dart';
import '../../../../core/models/score.dart';
import '../../../../core/storage/app_storage.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../reader/annotation/annotation_session.dart';
import '../../../reader/annotation/stamps/custom_stamps.dart';
import '../../../reader/marks/score_marks.dart';
import '../../../reader/practice/audio_library.dart';
import '../../../reader/settings/prefs_store.dart';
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

/// Brings a read MobileSheets backup into the library, song by song.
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
  late final _layers = AnnotationSession.layers.length;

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
      progress((done: i, total: songs.length, name: song.title));
      if (source.duplicates[song.id] case final had?) {
        result.duplicates++;
        scores[song.id] = had.id;
        continue;
      }
      if (!choices.has(OtherAppPart.scores) ||
          choices.skipTitles.contains(song.title.trim())) {
        continue;
      }
      try {
        final id = await _song(song);
        if (id != null) {
          scores[song.id] = id;
          result.scores++;
        }
      } on Object catch (e) {
        debugPrint('MobileSheets import of ${song.title} failed: $e');
        result.note(OtherAppNote.unreadFiles);
      }
    }
    progress((done: songs.length, total: songs.length, name: ''));
    library.batch(() => result.setlists = details.addGroups(source.ms, scores));
    if (AnnotationSession.layers.length != _layers) PrefsStore.save();
    await AppStorage.flush();
    return result;
  }

  /// Imports [song]; returns its score's id (null: nothing to import).
  Future<int?> _song(MsSong song) async {
    final target = await _score(song);
    if (target == null) return null;
    final library = source.library;
    library.update(details.apply(library.byId(target.scoreId), song));
    addSongMarks(song, target, bookmarks: choices.has(OtherAppPart.bookmarks));
    if (choices.has(OtherAppPart.markings)) {
      addSongInk(
        readMarks(source.db, song.id),
        song,
        target,
        result,
        layerOf: encoreLayer,
        imageStamp: _imageStamp,
      );
    }
    String? audioId;
    MsAudio? audio;
    if (choices.has(OtherAppPart.audio)) {
      (audioId, audio) = await _audio(song, target.scoreId);
    }
    addPractice(song, target.scoreId, audioId: audioId, audio: audio);
    if (song.midi.isNotEmpty) result.note(OtherAppNote.midi);
    if (song.notes.isNotEmpty) result.note(OtherAppNote.notes);
    return target.scoreId;
  }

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
          pages: stored.pages,
        );
        source.fingerprints.remember(stored.sha, score);
        return (
          scoreId: score.id,
          layout: MsLayout.run(0, stored.pages),
          sizes: await pageSizes(bytes),
        );
      case MsItem(:final file, :final stored, :final from, :final to):
        final (parent, sizes) = await _parent(file, stored);
        final marks = ScoreMarks.of(parent.id);
        final b = Bookmark(
          title: song.title.isEmpty ? file.name : song.title,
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
        result.note(OtherAppNote.unreadFiles, (built?.unread ?? 0) - locked);
        if (built == null) return null;
        final score = await library.importPdf(
          built.pdf,
          fileName: '${song.title}.pdf',
          title: song.title,
          pages: built.pages,
        );
        source.fingerprints.remember(plan.fingerprint, score);
        return (
          scoreId: score.id,
          layout: built.layout,
          sizes: await pageSizes(built.pdf),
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
        pages: stored.pages,
      );
      source.fingerprints.remember(stored.sha, parent);
    }
    return _parents[stored.sha] = (parent, await pageSizes(bytes));
  }

  /// [song]'s first audio track, added to the audio library on score
  /// [id] (nulls when there's none in the backup).
  Future<(String?, MsAudio?)> _audio(MsSong song, int id) async {
    if (song.audio.isEmpty) return (null, null);
    if (song.audio.length > 1) result.note(OtherAppNote.extraAudio);
    final a = song.audio.first;
    final blob = source.index.audio[a.id];
    if (blob == null) return (null, null);
    final file = File('${source.temp.path}${Platform.pathSeparator}${a.name}');
    await copyMsbBlob(source.path, blob, file.path);
    try {
      final added = await AudioLibrary.shared.importFile(
        XFile(file.path, name: a.name),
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
        final stamp = CustomStamps.shared.addImage(
          name.replaceAll(RegExp(r'\.\w+$'), ''),
          img.encodePng(image),
          image.width / image.height,
          tint: s.color != null,
        );
        return (id: stamp.items.first.text, height: image.height.toDouble());
      } on Object {
        return null;
      } finally {
        f.closeSync();
      }
    });
  }
}
