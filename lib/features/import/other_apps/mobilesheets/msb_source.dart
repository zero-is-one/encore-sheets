import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../../core/library/library.dart';
import '../../../../core/library/pdf_pages.dart';
import '../../../../core/library/pdf_sources.dart';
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
  /// changed: stored files (by SHA-1) and built songs (by their score's
  /// uid).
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
      plans[song.id] = planSong(song, stored, users);
    }
    final built = _builtScores();
    for (final song in ms.songs) {
      final plan = plans[song.id]!;
      if (built[song.id] ?? _existing(plan, song) case final score?) {
        duplicates[song.id] = score;
        fingerprints.look(score);
        if (plan case MsBuilt(:final fingerprint)) {
          final made = fingerprints.madePdf(fingerprint, score);
          // Imported before that was remembered: pages edited since count.
          if (made == null
              ? _pagesEdited(score)
              : !await fingerprints.stillHolds(score, made)) {
            _changed.add(score.uid);
          }
        }
      }
    }
  }

  /// The library's scores for the songs put together from files, by song
  /// id. Songs may be made of the same files: each has a score of its own,
  /// and one that could be another's is matched to none.
  Map<int, Score> _builtScores() {
    final found = <int, Score>{};
    final sameFiles = <String, List<MsSong>>{};
    for (final song in ms.songs) {
      if (plans[song.id] case MsBuilt(:final fingerprint)) {
        (sameFiles[fingerprint] ??= []).add(song);
      }
    }
    final remembered = fingerprints.uidsByName(_song);
    late final possible = _unsureScores();
    // Those that may be made of the same files as [score].
    List<Score> others(Score score) => [
      for (final s in possible.unsure)
        if (s.id != score.id &&
            (s.pages == score.pages || _pagesEdited(s) || _pagesEdited(score)))
          s,
    ];
    for (final MapEntry(key: fingerprint, value: songs) in sameFiles.entries) {
      final names = remembered[fingerprint] ?? const <String, String>{};
      // The songs each score may be of: remembered by id and title, or else
      // by one of them, when that leaves a single score (deleted ones
      // count too).
      final sure = <String, List<MsSong>>{};
      final likely = <String, List<MsSong>>{};
      final unknown = <MsSong>[];
      for (final song in songs) {
        final exact = names[_name(song)];
        final some = exact != null
            ? {exact}
            : {
                for (final MapEntry(key: name, value: uid) in names.entries)
                  if (name.startsWith('${song.id} ') ||
                      name.substring(name.indexOf(' ') + 1) == _title(song))
                    uid,
              };
        if (some.isEmpty) unknown.add(song);
        if (some.length != 1) continue;
        ((exact != null ? sure : likely)[some.single] ??= []).add(song);
      }
      likely.removeWhere((uid, _) => sure.containsKey(uid));
      final claims = {...sure, ...likely};
      for (final MapEntry(key: uid, value: by) in claims.entries) {
        final score = library.scoreByUid(uid);
        if (by.length != 1 || score == null || library.isTrashed(score.id)) {
          continue;
        }
        final song = by.single;
        // Known by its title only, which another's may be too.
        if (!names.keys.any((n) => n.startsWith('${song.id} ')) &&
            others(score)
                .any((s) => _titled(s, _title(song)) || _maybeRenamed(s))) {
          continue;
        }
        found[song.id] = score;
      }
      // Imported by an earlier version, which remembered the last score
      // only, and not of which song.
      final last = fingerprints.known(fingerprint);
      if (last == null || names.containsValue(last.uid)) continue;
      final rest = others(last);
      final alone = rest.isEmpty && !possible.erased;
      final left = songs.length == 1 && names.isEmpty && alone
          ? unknown
          : [
              for (final s in unknown)
                if (_titled(last, _title(s))) s,
            ];
      // Its title tells it from the others only while they all have the
      // ones they came with.
      if (left.length == 1 &&
          (rest.isEmpty ||
              !rest.any((s) => _titled(s, _title(left.single))) &&
                  ![last, ...rest].any(_maybeRenamed))) {
        found[left.single.id] = last;
      }
    }
    return found;
  }

  /// The scores, also in the Trash, an earlier version may have put
  /// together from any files: nothing remembers what they were made from,
  /// or says they came from elsewhere. [erased]: one erased from the Trash
  /// may have been such a score too.
  ({List<Score> unsure, bool erased}) _unsureScores() {
    final remembered = fingerprints.remembered;
    bool built(Score s) => switch (PdfSources.shared.firstOf(s.uid)) {
      // A file imported whole has its name.
      final from? =>
        from.origin == PdfOrigin.otherApp &&
            from.from == OtherApp.mobileSheets.name &&
            from.name.isEmpty,
      null => true,
    };
    return (
      unsure: [
        for (final s in library.scores.followedBy(
          library.trash.map((t) => t.score),
        ))
          if (!s.isItem &&
              !(s.file?.startsWith('asset:') ?? false) &&
              !remembered.contains(s.uid) &&
              built(s))
            s,
      ],
      erased: library.erasedScores.keys.any((id) => !remembered.contains(id)),
    );
  }

  /// Whether [score] may have had another title when it was imported: its
  /// details were edited after the import filled them in.
  static bool _maybeRenamed(Score score) => switch (score.addedAt) {
    final added? =>
      score.editedAt(ScoreSection.details).difference(added) >
          const Duration(seconds: 10),
    null => true,
  };

  /// Between a fingerprint and the [_name] of a song made from it.
  static const _song = ' song ';

  static String _title(MsSong song) => song.title.trim().toLowerCase();
  static bool _titled(Score score, String title) =>
      score.title.trim().toLowerCase() == title;
  static String _name(MsSong song) => '${song.id} ${_title(song)}';

  /// Remembers [score] as [song]'s, put together as [plan] says into a PDF
  /// with SHA-1 [made] (null: not known).
  void rememberBuilt(MsSong song, MsBuilt plan, Score score, {String? made}) =>
      fingerprints.remember(
        plan.fingerprint,
        score,
        made: made,
        also: ['${plan.fingerprint}$_song${_name(song)}'],
      );

  /// [rememberBuilt] for a score the library already had, unless it is.
  void rememberFound(MsSong song, Score had) {
    final plan = plans[song.id];
    if (plan is! MsBuilt) return;
    final f = plan.fingerprint;
    if (fingerprints.known('$f$_song${_name(song)}')?.id == had.id) return;
    rememberBuilt(song, plan, had, made: fingerprints.madePdf(f, had));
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
      fingerprints.movedSince(had) || _pagesChanged(plan, had);

  bool _pagesChanged(MsPlan? plan, Score had) => switch (plan) {
    MsItem() => inChangedBook(plan),
    MsWhole(:final stored) => _changed.contains(stored.sha),
    MsBuilt() => _changed.contains(had.uid),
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

  /// The library's score for [plan], [song]'s, if it has one (a built
  /// one's: see [_builtScores]).
  Score? _existing(MsPlan plan, MsSong song) => switch (plan) {
    MsMissing() || MsBuilt() => null,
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
