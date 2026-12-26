import 'dart:collection';

import 'package:material_ui/material_ui.dart';

import '../../../core/library/library.dart';
import '../../../core/library/library_import.dart';
import '../../../core/library/pdf_sources.dart';
import '../../../core/models/score.dart';
import '../../../core/models/score_section.dart';
import '../../../core/models/setlist.dart';
import '../../reader/marks/bookmark_import.dart';
import '../../reader/marks/score_marks.dart';
import '../../share/score_package.dart';
import '../../sync/local/section_stamper.dart';
import '../import_options.dart';
import '../naming/first_page.dart';
import '../naming/title_finder.dart';
import 'import_fingerprints.dart';
import 'import_naming.dart';
import 'import_readers.dart';
import 'import_report.dart';
import 'import_units.dart';

/// Where an import is: unit [index] (0-based) of [total], called [name].
typedef ImportProgress = ({int index, int total, String name});

/// Imports [units] into [library] with [options], one at a time, reporting
/// [progress]. [cancel] stops it after the unit being read (that one isn't
/// added). A unit that fails doesn't stop the rest; another library put in
/// place of [library] does.
class ImportJob {
  ImportJob(this.units, this.options, {Library? library})
    : library = library ?? Library.shared,
      progress = ValueNotifier((
        index: 0,
        total: units.length,
        name: units.isEmpty ? '' : units.first.name,
      ));

  final List<ImportUnit> units;
  final ImportOptions options;
  final Library library;
  final ValueNotifier<ImportProgress> progress;

  bool _cancelled = false;
  bool get cancelled => _cancelled;

  /// The setlists [ImportOptions.groups] asked for that this job made.
  final _madeSetlists = <String>[];

  /// The tunes added (by their place in the file) of books not all of whose
  /// tunes could be: trying such a book again leaves them out.
  final _addedTunes = <ImportUnit, Set<int>>{};

  /// The scores each unit stands for, by their place in the file: those it
  /// added, and those the library had already. The chosen setlists get them
  /// all, in the import's order.
  final _standsFor = <ImportUnit, SplayTreeMap<int, int>>{};

  /// A job that imports [units] again with the same choices: into the
  /// setlists this one made rather than new ones. A typed title was for the
  /// whole import: only kept when that was one file.
  ImportJob retry(List<ImportUnit> units) {
    final g = options.groups;
    return ImportJob(
      units,
      options.copyWith(
        title: this.units.length == 1 ? options.title : '',
        groups: _madeSetlists.isEmpty
            ? g
            : g.copyWith(
                setlists: [...g.setlists, ..._madeSetlists],
                newSetlists: const [],
              ),
      ),
      library: library,
    ).._addedTunes.addAll(_addedTunes);
  }

  void cancel() => _cancelled = true;

  Future<ImportReport> run() async {
    final fingerprints = ImportFingerprints(library);
    final outcomes = <ImportOutcome>[];
    for (final (i, unit) in units.indexed) {
      if (_cancelled || library.isReplaced) break;
      progress.value = (index: i, total: units.length, name: unit.name);
      final ImportOutcome outcome;
      try {
        outcome = unit.kind == ImportKind.package
            ? ImportOutcome(unit.name, scores: await _package(unit))
            : await _import(unit, fingerprints);
      } on ImportFailure catch (e) {
        outcomes.add(
          ImportOutcome(
            unit.name,
            problem: e.problem,
            detail: e.detail,
            unit: unit,
          ),
        );
        continue;
      } on Object catch (e) {
        debugPrint('Import of ${unit.name} failed: $e');
        outcomes.add(
          ImportOutcome(
            unit.name,
            problem: ImportProblem.failed,
            error: e,
            unit: unit,
          ),
        );
        continue;
      }
      if (_cancelled && outcome.scores.isEmpty && outcome.added) {
        // Nor does what the library has of it already go in the setlists.
        _standsFor.remove(unit);
        break;
      }
      outcomes.add(outcome);
    }
    if (library.isReplaced) {
      // What it added went with that library.
      return ImportReport([
        ImportOutcome(
          progress.value.name,
          problem: ImportProblem.failed,
          error: const LibraryGone(),
        ),
      ], total: units.length);
    }
    final scores = {for (final unit in units) ...?_standsFor[unit]?.values}
        .toList();
    if (scores.isNotEmpty) {
      for (final id in options.groups.setlists) {
        if (library.setlistById(id) != null) library.addToSetlist(id, scores);
      }
      for (final name in options.groups.newSetlists) {
        final made = library.saveSetlist(
          Setlist(id: 'new', name: name, meta: '', scoreIds: scores),
        );
        _madeSetlists.add(made.id);
      }
    }
    return ImportReport(outcomes, total: units.length, cancelled: _cancelled);
  }

  Future<List<Score>> _package(ImportUnit unit) async {
    final bytes = await unit.files.single.readAsBytes();
    if (bytes.isEmpty) throw const ImportFailure(ImportProblem.empty);
    try {
      final scores = await importPackage(
        bytes,
        cancelled: () => _cancelled,
        library: library,
      );
      _standsFor[unit] = SplayTreeMap.of({
        for (final (i, s) in scores.indexed) i: s.id,
      });
      return scores;
    } on FormatException catch (e) {
      debugPrint('Import of ${unit.name} failed: $e');
      throw const ImportFailure(ImportProblem.unreadable);
    }
  }

  /// Reads, checks and adds one unit: one score, or one per tune of an ABC
  /// book (its duplicate tunes left out). A tune that can't be added doesn't
  /// stop the rest: the outcome has both the scores and the problem. An
  /// empty outcome that's [added] means it was cancelled part way.
  Future<ImportOutcome> _import(
    ImportUnit unit,
    ImportFingerprints fingerprints,
  ) async {
    var leftOut = 0;
    final reads = await readUnits(
      unit,
      pdfTitles: options.pdfTitle,
      onLeftOut: (tunes) => leftOut = tunes,
    );
    final before = _addedTunes[unit] ?? const <int>{};
    final standsFor = _standsFor[unit] = SplayTreeMap();
    final fresh = <ReadUnit>[];
    for (final (i, r) in reads.indexed) {
      if (before.contains(i)) continue;
      final had = options.duplicates == DuplicateRule.skip
          ? await fingerprints.find(
              r.fingerprint,
              pdf: r.original ? r.pdf : null,
            )
          : null;
      had == null ? fresh.add(r) : standsFor[i] = had.id;
    }
    if (_cancelled) return ImportOutcome(unit.name);
    if (fresh.isEmpty) throw const ImportFailure(ImportProblem.duplicate);
    final scores = <Score>[];
    final tunes = {...before};
    Object? failure;
    for (final read in fresh) {
      if (_cancelled) break;
      try {
        final score = await _add(
          unit,
          read,
          fingerprints,
          // Untitled tunes of a book: "book", "book 2", "book 3" …
          number: reads.length > 1 ? reads.indexOf(read) + 1 : 0,
          only: units.length == 1 && reads.length == 1,
        );
        if (score == null) continue;
        scores.add(score);
        final at = reads.indexOf(read);
        tunes.add(at);
        standsFor[at] = score.id;
      } on Object catch (e) {
        if (reads.length == 1) rethrow;
        debugPrint('Import of a tune of ${unit.name} failed: $e');
        failure ??= e;
      }
    }
    if (failure == null) {
      return ImportOutcome(unit.name, scores: scores, leftOut: leftOut);
    }
    _addedTunes[unit] = tunes;
    final known = failure is ImportFailure ? failure : null;
    return ImportOutcome(
      unit.name,
      scores: scores,
      leftOut: leftOut,
      problem: known?.problem ?? ImportProblem.failed,
      detail: known?.detail ?? '',
      error: known == null ? failure : null,
      unit: unit,
    );
  }

  /// Adds [read] (tune [number] of its file, 0 : the only one) as a score.
  /// [only]: it's the whole import, so a typed title names it. Null when
  /// cancelled part way.
  Future<Score?> _add(
    ImportUnit unit,
    ReadUnit read,
    ImportFingerprints fingerprints, {
    int number = 0,
    bool only = false,
  }) async {
    final facts = await inspectPdf(
      read.pdf,
      outline: options.outlineBookmarks && read.original,
      crops: options.autoCrop,
      cancelled: () => _cancelled,
    );
    if (_cancelled) return null;
    var named = nameFromFile(unit.fileName, options.naming);
    if (number > 1) {
      named = (title: '${named.title} $number', composer: named.composer);
    }
    final typed = only ? options.title.trim() : '';
    // A title typed or saved in the file is better than one read.
    final printed = options.readNames && typed.isEmpty && read.title.isEmpty
        ? await readUnitNames(unit)
        : noNames;
    if (_cancelled) return null;
    final g = options.groups;
    var score = await library.importPdf(
      read.pdf,
      fileName: unit.fileName,
      title: typed.isNotEmpty
          ? typed
          : read.title.isNotEmpty
          ? read.title
          : printed.title.isNotEmpty
          ? printed.title
          : named.title,
      composer: g.composers.isNotEmpty
          ? g.composers.join(', ')
          : read.composer.isNotEmpty
          ? read.composer
          : printed.composer.isNotEmpty
          ? printed.composer
          : named.composer,
      pages: facts.pages,
      tags: g.tags,
      libraries: g.libraries
          .where((uid) => library.libraryByUid(uid) != null)
          .toList(),
      source: fileSources[unit.files.first] ?? PdfSource.file(unit.fileName),
    );
    library.checkInUse();
    if (g.genres.isNotEmpty || g.key.isNotEmpty) {
      library.update(
        score.copyWith(era: g.genres.join(', '), keySignature: g.key),
      );
      // Part of the import, not an edit after it: sync tells them apart.
      library.stampSections(score.id, const [
        ScoreSection.details,
      ], score.editedAt(ScoreSection.details));
      score = library.byId(score.id);
    }
    fingerprints.remember(read.fingerprint, score);
    _addMarks(score, facts);
    return score;
  }

  /// Saves the crops and outline bookmarks [facts] found.
  void _addMarks(Score score, PdfFacts facts) {
    final bookmarks = bookmarksFromOutline(facts.outline, facts.pages);
    if (facts.crops.isEmpty && bookmarks.isEmpty) return;
    final marks = ScoreMarks.of(score.id);
    marks.crops.addAll(facts.crops);
    marks.bookmarks.addAll(bookmarks);
    // Dated as the import, not as an edit after it.
    SectionStamper.quietlySync(marks.changed);
  }
}
