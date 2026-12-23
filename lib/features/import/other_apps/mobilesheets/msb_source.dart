import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../../core/library/library.dart';
import '../../../../core/library/pdf_pages.dart';
import '../../../../core/models/score.dart';
import '../../../../core/models/score_section.dart';
import '../../job/import_fingerprints.dart';
import '../existing_item.dart';
import '../other_app.dart';
import 'msb_db.dart';
import 'msb_file.dart';
import 'msb_import_job.dart';
import 'msb_model.dart';
import 'msb_plan.dart';

/// Reads the MobileSheets backup at [path] (named [name], without its
/// extension) far enough to show what it holds: its library, where each
/// file is, which songs the library already has. Throws
/// [MsbFormatException] for a file that isn't a backup. [copy] is a
/// temporary folder holding only it, deleted with the source.
Future<OtherAppBackup> openMobileSheetsBackup(
  String path, {
  required String name,
  Library? library,
  Directory? temp,
  Directory? copy,
  bool Function()? cancelled,
}) async {
  final lib = library ?? Library.shared;
  final dir = await (temp ?? await getTemporaryDirectory()).createTemp('msb');
  MsbDatabase? db;
  try {
    final index = await indexMsb(
      path,
      databasePath: '${dir.path}${Platform.pathSeparator}library.db',
      openDatabase: (p) async {
        db = MsbDatabase.open(p);
        return db!.slotsOf;
      },
      cancelled: cancelled,
    );
    final source = MsbSource._(path, dir, copy, index, db!, db!.read(), lib);
    await source._survey();
    return source.backup(name);
  } on Object {
    db?.close();
    await deleteTemporary(dir);
    rethrow;
  }
}

/// A MobileSheets backup, read and ready to import.
class MsbSource implements OtherAppSource {
  MsbSource._(
    this.path,
    this.temp,
    this._copy,
    this.index,
    this.db,
    this.ms,
    this.library,
  );

  final String path;
  final Directory temp;
  final Directory? _copy;
  final MsbIndex index;
  final MsbDatabase db;
  final MsLibrary ms;
  final Library library;

  /// Every score file the backup holds, by Files.Id.
  final stored = <int, MsStored>{};

  /// Library scores already made from a stored file, by its SHA-1.
  final existing = <String, Score>{};

  /// What the library's score no longer holds the PDF of, its pages
  /// changed: stored files (by SHA-1) and built songs (by fingerprint).
  final _changed = <String>{};
  final plans = <int, MsPlan>{};

  /// Songs the library already has, by song id.
  final duplicates = <int, Score>{};

  late final fingerprints = ImportFingerprints(library);

  Future<void> _survey() async {
    final byBlob = <int, MsStored>{};
    final files = {
      for (final s in ms.songs)
        for (final f in s.files) f.id: f,
    };
    for (final MapEntry(key: id, value: blob) in index.files.entries) {
      final file = files[id];
      if (byBlob[blob.offset] case final known?) {
        stored[id] = known;
        continue;
      }
      final bytes = await readMsbBlob(path, blob);
      final sha = await ImportFingerprints.ofAsync([bytes]);
      final pdf = file?.type == MsFileType.pdf;
      final s = (
        blob: blob,
        sha: sha,
        // One that doesn't open has none.
        pages: pdf ? (await checkPdf(bytes)).pages ?? 0 : 0,
      );
      byBlob[blob.offset] = stored[id] = s;
      if (pdf) {
        if (await fingerprints.find(sha, pdf: bytes) case final score?) {
          existing[sha] = score;
          if (!await fingerprints.stillHolds(score, sha)) _changed.add(sha);
        }
      }
    }
    final users = <String, int>{};
    for (final song in ms.songs) {
      final shas = {for (final f in songFiles(song)) ?stored[f.id]?.sha};
      for (final sha in shas) {
        users[sha] = (users[sha] ?? 0) + 1;
      }
    }
    for (final song in ms.songs) {
      final plan = plans[song.id] = planSong(song, stored, users);
      if (_existing(plan, song) case final score?) {
        duplicates[song.id] = score;
        fingerprints.look(score);
        if (plan case MsBuilt(:final fingerprint)) {
          final made = fingerprints.madePdf(fingerprint);
          // Imported before that was remembered: pages edited since count.
          if (made == null
              ? _pagesEdited(score)
              : !await fingerprints.stillHolds(score, made)) {
            _changed.add(fingerprint);
          }
        }
      }
    }
  }

  /// Whether the pages of [score] were edited since it was added, which
  /// dates them too, a moment after.
  static bool _pagesEdited(Score score) => switch (score.addedAt) {
    final added? =>
      score.editedAt(ScoreSection.document).difference(added) >
          const Duration(seconds: 1),
    null => false,
  };

  /// Whether [plan] is a song of a book the library has with other pages.
  bool inChangedBook(MsPlan? plan) => switch (plan) {
    MsItem(:final stored) => switch (existing[stored.sha]) {
      final book? => bookChanged(
        library,
        book,
        stored.pages,
        samePdf:
            !_changed.contains(stored.sha) && !fingerprints.movedSince(book),
      ),
      null => false,
    },
    _ => false,
  };

  /// Whether the pages of [had], the library's score for [plan], were
  /// changed, up to now.
  bool pagesChanged(MsPlan? plan, Score had) =>
      fingerprints.movedSince(had) || _pagesChanged(plan);

  bool _pagesChanged(MsPlan? plan) => switch (plan) {
    MsItem() => inChangedBook(plan),
    MsWhole(:final stored) => _changed.contains(stored.sha),
    MsBuilt(:final fingerprint) => _changed.contains(fingerprint),
    MsMissing() || null => false,
  };

  /// What the item made of [song], a part of [file], is called.
  static String itemTitle(MsSong song, MsFile file) =>
      song.title.isEmpty ? file.name : song.title;

  /// What the backup's songs are called, in lower case.
  late final _titles = {
    for (final song in ms.songs)
      for (final f in songFiles(song).take(1))
        itemTitle(song, f).trim().toLowerCase(),
  };

  /// The library's score for [plan], [song]'s, if it has one.
  Score? _existing(MsPlan plan, MsSong song) => switch (plan) {
    MsMissing() => null,
    MsWhole(:final stored) => existing[stored.sha],
    MsItem(:final file, :final stored, :final from, :final to) =>
      switch (existing[stored.sha]) {
        final book? => existingItem(
          library,
          book,
          from: from,
          to: to,
          pages: stored.pages,
          samePdf: !_changed.contains(stored.sha),
          title: itemTitle(song, file),
          taken: {for (final s in duplicates.values) s.id},
          titles: _titles,
        ),
        null => null,
      },
    MsBuilt(:final fingerprint) => fingerprints.known(fingerprint),
  };

  OtherAppBackup backup(String name) {
    final songs = [
      for (final s in ms.songs)
        if (plans[s.id] is! MsMissing) s,
    ];
    final titles = {
      for (final s in library.scores)
        if (!library.isTrashed(s.id)) s.title.trim().toLowerCase(),
    };
    final same = <String>{
      for (final s in songs)
        if (!duplicates.containsKey(s.id) &&
            s.title.trim().isNotEmpty &&
            titles.contains(s.title.trim().toLowerCase()))
          s.title.trim(),
    };
    var marks = 0;
    for (final r in db.rows('SELECT COUNT(*) AS n FROM AnnotationsBase')) {
      marks = r['n'] as int? ?? 0;
    }
    final bookmarks = [
      for (final s in songs) s.bookmarks.length + s.links.length,
    ].fold(0, (a, b) => a + b);
    final fields = {
      for (final s in songs)
        for (final e in s.fields.entries)
          if (e.value.isNotEmpty && e.key != MsField.signature) e.key,
    };
    var audioBytes = 0;
    for (final s in songs) {
      if (s.audio.isEmpty) continue;
      audioBytes += index.audio[s.audio.first.id]?.length ?? 0;
    }
    return OtherAppBackup(
      app: OtherApp.mobileSheets,
      name: name,
      counts: {
        OtherAppPart.scores: songs.length,
        OtherAppPart.setlists: ms.setlists.length,
        OtherAppPart.markings: marks,
        OtherAppPart.bookmarks: bookmarks,
        OtherAppPart.categories: fields.length,
      },
      audioBytes: audioBytes,
      duplicates: duplicates.length,
      missingFiles: ms.songs.length - songs.length,
      collections: ms.collections.length,
      sameTitles: same.toList()..sort(),
      source: this,
    );
  }

  @override
  Future<OtherAppResult> run(
    OtherAppChoices choices, {
    required void Function(OtherAppProgress p) progress,
    required bool Function() cancelled,
  }) => MsbImportJob(this, choices).run(progress, cancelled);

  @override
  Future<void> dispose() async {
    db.close();
    await deleteTemporary(temp);
    await deleteTemporary(_copy);
  }
}
