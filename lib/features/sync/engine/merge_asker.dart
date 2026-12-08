import '../../../core/models/score_section.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';

/// What a merge question is about.
enum QuestionKind {
  /// Both sides have a part of a score and it differs.
  section,

  /// Only one side has the score ([MergeQuestion.onlyOn]).
  onlyOne,

  /// One side deleted the score after the other last changed it.
  deleted,

  /// Both sides have a setlist or library and it differs.
  group,

  /// Only one side has the setlist or library.
  groupOnlyOne,
}

/// A difference the user is asked about ("Ask me" rules).
class MergeQuestion {
  const MergeQuestion({
    required this.kind,
    required this.title,
    this.uid = '',
    this.section,
    this.groupKind,
    this.here,
    this.there,
    this.hereAt,
    this.thereAt,
    this.onlyOn,
  });

  final QuestionKind kind;

  /// The score's or group's uid.
  final String uid;

  /// The score's or group's name.
  final String title;
  final ScoreSection? section;
  final GroupKind? groupKind;

  /// Each side's version: a [SectionValue], [SideGroup] or [SideScore];
  /// null where the side has none.
  final Object? here;
  final Object? there;
  final DateTime? hereAt;
  final DateTime? thereAt;

  /// Tells this question apart from every other in a sync.
  String get key =>
      '${kind.name}|$uid|${section?.name ?? groupKind?.name ?? ''}';

  /// The lane the change it decides shows in.
  Lane get lane => switch (kind) {
    QuestionKind.section => laneOf(section ?? ScoreSection.details),
    QuestionKind.onlyOne => Lane.newScores,
    QuestionKind.deleted => Lane.trash,
    QuestionKind.group || QuestionKind.groupOnlyOne => Lane.groups,
  };

  /// For [QuestionKind.onlyOne], [QuestionKind.deleted] and
  /// [QuestionKind.groupOnlyOne]: the side that has it.
  final SyncSide? onlyOn;
}

/// The user's answer: which side's version is kept ([pick], null to skip),
/// and whether it answers every remaining difference too.
typedef MergeAnswer = ({SyncSide? pick, bool forAll});

/// Asks the user about differences while a sync is planned.
abstract class MergeAsker {
  /// Which side's version wins (null: skip, leave both as they are).
  Future<MergeAnswer> ask(MergeQuestion q);

  /// Which of [candidates] (on [side]) is the same piece as [score] (on
  /// the other side); null when none is.
  Future<String?> whichScore(
    SideScore score,
    SyncSide side,
    List<SideScore> candidates,
  );
}
