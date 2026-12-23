import '../../../core/l10n/l10n.dart';
import '../../../core/models/score.dart';
import 'import_units.dart';

/// Why a file wasn't imported.
enum ImportProblem {
  empty,
  unsupported,
  audio,
  passwordProtected,
  unreadable,
  duplicate,
  failed;

  String reason(AppLocalizations l10n) => switch (this) {
    empty => l10n.importProblemEmpty,
    unsupported => l10n.importProblemUnsupported,
    audio => l10n.importProblemAudio,
    passwordProtected => l10n.importProblemPassword,
    unreadable => l10n.importProblemUnreadable,
    duplicate => l10n.importProblemDuplicate,
    failed => l10n.importProblemFailed,
  };
}

/// Thrown while reading a file that can't be imported.
class ImportFailure implements Exception {
  const ImportFailure(this.problem, [this.detail = '']);

  final ImportProblem problem;

  /// The underlying error, for [ImportProblem.failed].
  final String detail;

  @override
  String toString() => 'ImportFailure(${problem.name}: $detail)';
}

/// What happened to one unit of an import: the scores it added, or the
/// [problem] that stopped it. An ABC book can have both, when only some of
/// its tunes were added.
class ImportOutcome {
  const ImportOutcome(
    this.name, {
    this.scores = const [],
    this.leftOut = 0,
    this.problem,
    this.detail = '',
    this.error,
    this.unit,
  });

  final String name;
  final List<Score> scores;

  /// How many tunes of an ABC book couldn't be read.
  final int leftOut;
  final ImportProblem? problem;
  final String detail;

  /// The error behind an [ImportProblem.failed], for a plain explanation
  /// and its technical details.
  final Object? error;

  /// The unit this is about, so a failed one can be tried again.
  final ImportUnit? unit;

  bool get added => problem == null;

  /// This, also with [earlier] scores of the same unit.
  ImportOutcome after(List<Score> earlier) => ImportOutcome(
    name,
    scores: [...earlier, ...scores],
    leftOut: leftOut,
    problem: problem,
    detail: detail,
    error: error,
    unit: unit,
  );

  /// Something that might work when tried again: an unexpected error or an
  /// unreadable file (one still downloading, say), not a duplicate or a
  /// kind of file that can't be imported.
  bool get retryable =>
      unit != null &&
      (problem == ImportProblem.failed || problem == ImportProblem.unreadable);
}

/// Everything an import did, file by file.
class ImportReport {
  const ImportReport(this.outcomes, {this.total = 0, this.cancelled = false});

  final List<ImportOutcome> outcomes;

  /// How many units there were (some are left out when [cancelled]).
  final int total;
  final bool cancelled;

  List<Score> get added => [for (final o in outcomes) ...o.scores];

  int get succeeded => outcomes.where((o) => o.added).length;

  /// The files that weren't imported, or not whole.
  List<ImportOutcome> get problems => [
    for (final o in outcomes)
      if (!o.added || o.leftOut > 0) o,
  ];

  List<ImportOutcome> get retryable => [
    for (final o in outcomes)
      if (o.retryable) o,
  ];
}
