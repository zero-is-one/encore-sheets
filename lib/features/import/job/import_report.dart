import '../../../core/l10n/l10n.dart';
import '../../../core/models/score.dart';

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
/// [problem] that stopped it.
class ImportOutcome {
  const ImportOutcome(
    this.name, {
    this.scores = const [],
    this.problem,
    this.detail = '',
  });

  final String name;
  final List<Score> scores;
  final ImportProblem? problem;
  final String detail;

  bool get added => problem == null;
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

  List<ImportOutcome> get problems => [
    for (final o in outcomes)
      if (!o.added) o,
  ];
}
