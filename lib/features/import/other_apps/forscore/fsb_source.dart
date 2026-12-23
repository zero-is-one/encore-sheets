import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/library/library.dart';
import '../../../../core/library/pdf_pages.dart';
import '../../../../core/models/score.dart';
import '../../job/import_fingerprints.dart';
import '../../job/import_units.dart';
import '../existing_item.dart';
import '../other_app.dart';
import 'bplist.dart';
import 'fsb_file.dart';
import 'fsb_import_job.dart';
import 'fsb_library.dart';
import 'unicode_compose.dart';

/// A PDF the backup holds, as read when it was opened.
class FsPdf {
  FsPdf(this.record, this.file, this.sha, this.pages);

  final FsbRecord record;

  /// Its file name, composed.
  final String file;
  final String sha;
  final int pages;

  /// What the library list says about it (null: nothing).
  FsScore? meta;

  /// The library's score holding the same PDF.
  Score? existing;

  /// [existing] still holds this very PDF (its pages weren't changed).
  bool samePdf = true;
}

/// One score the import makes: a PDF, or an item (a bookmarked range of
/// one).
class FsUnit {
  FsUnit(this.id, this.pdf, this.title, {this.item});

  final int id;
  final FsPdf pdf;
  final String title;

  /// The range bookmark the item is made from (null: the whole PDF).
  final FsBookmark? item;

  /// The library's score this already is.
  Score? existing;
}

const _documents = '{%DOCUMENTS_DIR%}/';
const _aux = '{%AUX_DIR%}/';

/// Reads the forScore backup at [path] (named [name], without its
/// extension) far enough to show what it holds. Throws
/// [FsbFormatException] for a file that isn't a forScore backup. [copy] is
/// a temporary folder holding only it, deleted with the source.
Future<OtherAppBackup> openForScoreBackup(
  String path, {
  required String name,
  Library? library,
  Directory? temp,
  Directory? copy,
  bool Function()? cancelled,
}) async {
  final index = await indexFsb(path, cancelled: cancelled);
  final source = FsbSource._(
    path,
    index,
    library ?? Library.shared,
    temp,
    copy,
  );
  await source._survey(cancelled);
  return source.backup(name);
}

/// A forScore backup, read and ready to import.
class FsbSource implements OtherAppSource {
  FsbSource._(this.path, this.index, this.library, this.temp, this._copy);

  final String path;
  final FsbIndex index;
  final Library library;

  /// Where audio is unpacked on its way into the library (null: the
  /// system's temporary folder).
  final Directory? temp;
  final Directory? _copy;

  /// The library list (null: none could be read; scores are named after
  /// their files).
  FsLibrary? fs;

  final pdfs = <FsPdf>[];

  /// Copies of a PDF that aren't scores of their own, and the file that
  /// stands for them (lower-case names).
  final _copies = <String, String>{};
  final units = <FsUnit>[];

  /// Records that aren't PDFs, by composed file name (audio, among others).
  final documents = <String, FsbRecord>{};

  /// Pages with drawings, by composed file name.
  final markedPages = <String, Set<int>>{};

  /// Records that couldn't be read: an unsafe or undecodable name, or
  /// damaged data.
  var unread = 0;

  /// PDFs that ask for a password.
  var locked = 0;

  /// PDFs the backup holds that don't open ([locked], or damaged), by
  /// lower-case file name: not [missing].
  final _unusable = <String>{};

  /// Scores the library list names whose PDF the backup doesn't hold.
  var missing = 0;

  late final fingerprints = ImportFingerprints(library);

  Future<void> _survey(bool Function()? cancelled) async {
    unread = index.unreadNames;
    final seen = <(String, String)>{};
    for (final (i, r) in index.records.indexed) {
      if (cancelled?.call() ?? false) break;
      if (r.path == null) {
        unread++;
        continue;
      }
      var name = r.name;
      if (name.startsWith(_aux) || _isMarking(name)) {
        name = name.startsWith(_aux) ? name.substring(_aux.length) : name;
        final bar = name.lastIndexOf('|');
        final page = int.tryParse(name.substring(bar + 1).split('.').first);
        if (page != null) {
          markedPages
              .putIfAbsent(composeUnicode(name.substring(0, bar)), () => {})
              .add(page);
        }
        continue;
      }
      try {
        final head = await readFsbHead(path, r);
        if (fs == null && i < 2 && isBplist(head)) {
          final plist = readBplist(await readFsbRecord(path, r));
          if (plist is Map<String, Object?>) fs = readFsLibrary(plist);
          continue;
        }
        if (name.startsWith(_documents)) {
          name = name.substring(_documents.length);
        } else if (name.endsWith('|pdfData')) {
          name = name.substring(0, name.length - '|pdfData'.length);
        }
        final file = composeUnicode(name.split('/').last);
        if (!looksLikePdf(head)) {
          documents[file] = r;
          continue;
        }
        final bytes = await readFsbRecord(path, r);
        final sha = sha1.convert(bytes).toString();
        // The same file twice comes in once.
        if (!seen.add((sha, file.toLowerCase()))) continue;
        final (:pages, locked: asks) = await checkPdf(bytes);
        if (pages == null) {
          _unusable.add(file.toLowerCase());
          asks ? locked++ : unread++;
          continue;
        }
        final pdf = FsPdf(r, file, sha, pages);
        pdf.existing = await fingerprints.find(sha, pdf: bytes);
        pdfs.add(pdf);
      } on Object catch (e) {
        debugPrint('forScore backup: ${r.name} unreadable: $e');
        unread++;
      }
    }
    await _plan();
  }

  static bool _isMarking(String name) =>
      name.contains('|') &&
      RegExp(r'\.(png|4se)$', caseSensitive: false).hasMatch(name);

  Future<void> _plan() async {
    final scores = fs?.scores ?? const {};
    final byLower = {for (final s in scores.values) s.file.toLowerCase(): s};
    for (final pdf in pdfs) {
      pdf.meta = scores[pdf.file] ?? byLower[pdf.file.toLowerCase()];
    }
    _dropCopies();
    for (final pdf in pdfs) {
      if (pdf.existing case final had?) {
        pdf.samePdf = await fingerprints.stillHolds(had, pdf.sha);
      }
    }
    for (final pdf in pdfs) {
      final meta = pdf.meta;
      final title = meta?.title.isNotEmpty ?? false
          ? meta!.title
          : stemOf(pdf.file).trim();
      units.add(FsUnit(units.length, pdf, title)..existing = pdf.existing);
      for (final b in meta?.bookmarks ?? const <FsBookmark>[]) {
        if (!b.isRange || b.first >= pdf.pages) continue;
        final item = FsUnit(
          units.length,
          pdf,
          b.title.isEmpty ? '$title ${b.first + 1}' : b.title,
          item: b,
        );
        item.existing = _existingItem(item);
        units.add(item);
      }
    }
    final held = {for (final p in pdfs) p.file.toLowerCase(), ..._unusable};
    missing = scores.values
        .where(
          (s) =>
              extensionOf(s.file) == 'pdf' &&
              !held.contains(s.file.toLowerCase()) &&
              (s.title.isNotEmpty || s.bookmarks.isNotEmpty),
        )
        .length;
    for (final MapEntry(:key, :value)
        in fs?.markedPages.entries ?? const <MapEntry<String, Set<int>>>[]) {
      markedPages.putIfAbsent(key, () => {}).addAll(value);
    }
  }

  /// One PDF under several names: each the library list knows is a score
  /// of its own there, with its own details, and stays one here. The rest
  /// come in once.
  void _dropCopies() {
    final bySha = <String, List<FsPdf>>{};
    for (final p in pdfs) {
      bySha.putIfAbsent(p.sha, () => []).add(p);
    }
    for (final same in bySha.values) {
      if (same.length == 1) continue;
      final listed = [
        for (final p in same)
          if (p.meta != null) p,
      ];
      final keep = listed.isEmpty ? [same.first] : listed;
      for (final p in same) {
        if (keep.contains(p)) continue;
        pdfs.remove(p);
        _copies[p.file.toLowerCase()] = keep.first.file.toLowerCase();
      }
      // Which of them the library has: by name if remembered, else the
      // first stands for the score holding this PDF.
      final had = same.first.existing;
      final known = [for (final p in keep) fingerprints.known(_named(p))];
      var free = had != null && !known.any((k) => k?.id == had.id);
      for (final (i, p) in keep.indexed) {
        p.existing = known[i];
        if (p.existing == null && free) {
          p.existing = had;
          free = false;
        }
      }
    }
  }

  static String _named(FsPdf p) => '${p.sha} ${p.file.toLowerCase()}';

  /// Remembers that [score] was made from [pdf], so importing it again
  /// finds it, also among copies of the same PDF.
  void remember(FsPdf pdf, Score score) {
    if (fingerprints.known(pdf.sha) == null) {
      fingerprints.remember(pdf.sha, score);
    }
    fingerprints.remember(_named(pdf), score);
  }

  /// The library's score for the bookmarked item [u] if it has one.
  Score? _existingItem(FsUnit u) {
    final FsUnit(:pdf, item: b!) = u;
    final book = pdf.existing;
    if (book == null) return null;
    return existingItem(
      library,
      book,
      from: b.first,
      to: b.last < pdf.pages ? b.last : pdf.pages - 1,
      pages: pdf.pages,
      samePdf: pdf.samePdf,
      title: u.title,
      taken: {
        for (final other in units)
          if (other.item != null) ?other.existing?.id,
      },
      titles: {
        for (final m in pdf.meta?.bookmarks ?? const <FsBookmark>[])
          m.title.trim().toLowerCase(),
      },
    );
  }

  /// The unit a setlist entry stands for: a bookmark's item when it names
  /// one, else the whole PDF.
  FsUnit? unitFor(FsEntry e) {
    final named = e.file.toLowerCase();
    final file = _copies[named] ?? named;
    final of = units.where((u) => u.pdf.file.toLowerCase() == file).toList();
    if (of.isEmpty) return null;
    final title = e.title.toLowerCase();
    bool titled(FsUnit u) => u.title.toLowerCase() == title;
    final items = of.where((u) => u.item != null);
    final there = items.where((u) => u.item!.first == e.first);
    // Several can start on the same page.
    return there.where(titled).firstOrNull ??
        there.firstOrNull ??
        items.where(titled).firstOrNull ??
        of.first;
  }

  OtherAppBackup backup(String name) {
    final titles = {
      for (final s in library.scores)
        if (!library.isTrashed(s.id)) s.title.trim().toLowerCase(),
    };
    final same = <String>{
      for (final u in units)
        if (u.existing == null && titles.contains(u.title.toLowerCase()))
          u.title,
    };
    final metas = [for (final p in pdfs) ?p.meta];
    final pageMarks = [
      for (final m in metas)
        for (final b in m.bookmarks)
          if (!b.isRange) b,
    ].length;
    final fields = {
      for (final m in metas) ...[
        if (m.composer.isNotEmpty) 'composer',
        if (m.genre.isNotEmpty) 'genre',
        if (m.key != null) 'key',
        if (m.labels.isNotEmpty) 'labels',
        if (m.keywords.isNotEmpty) 'keywords',
      ],
    };
    final setlists = (fs?.setlists ?? const <FsSetlist>[])
        .where((s) => s.entries.any((e) => unitFor(e) != null))
        .length;
    var audioBytes = 0;
    for (final m in metas) {
      if (m.tracks.isEmpty) continue;
      audioBytes += documents[m.tracks.first]?.length ?? 0;
    }
    return OtherAppBackup(
      app: OtherApp.forScore,
      name: name,
      counts: {
        OtherAppPart.scores: units.length,
        OtherAppPart.setlists: setlists,
        OtherAppPart.bookmarks: pageMarks,
        OtherAppPart.categories: fields.length,
      },
      audioBytes: audioBytes,
      duplicates: units.where((u) => u.existing != null).length,
      missingFiles: missing,
      collections: {for (final m in metas) ...m.libraries}.length,
      sameTitles: same.toList()..sort(),
      onlyFiles: fs == null,
      source: this,
    );
  }

  @override
  Future<OtherAppResult> run(
    OtherAppChoices choices, {
    required void Function(OtherAppProgress p) progress,
    required bool Function() cancelled,
  }) => FsbImportJob(this, choices).run(progress, cancelled);

  /// Nothing is unpacked ahead: each file is read from the backup when
  /// it's needed.
  @override
  Future<void> dispose() => deleteTemporary(_copy);
}
