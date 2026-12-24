import '../model/sync_options.dart';

/// How a difference between the two sides is settled.
enum MergeRule {
  /// The side that changed since the last sync wins; if both did, the one
  /// changed most recently. Two-way, markings are merged page by page and
  /// the other version is kept on a hidden layer.
  newest,

  /// A dialog asks about each difference.
  ask,

  /// Only scores and groups missing on one side are added; the rest is
  /// left alone.
  onlyNew,

  /// New items are added; a dialog asks about each other difference.
  onlyNewAsk,

  /// This device's version always wins.
  alwaysThis,

  /// The other side's version always wins.
  alwaysOther;

  bool get asks => this == ask || this == onlyNewAsk;
}

/// What happens to linked audio tracks.
enum AudioMode {
  /// Tracks aren't compared or changed.
  ignore,

  /// Track settings sync; the files themselves aren't sent (for devices
  /// that keep the same audio files).
  noTransfer,

  /// Track settings and files sync.
  transfer,
}

/// What the planner goes by: more than a sync can be told ([SyncOptions])
/// until the planner is replaced (docs/library-sync-plan.md).
class PlannerOptions {
  const PlannerOptions({
    this.direction = SyncDirection.twoWay,
    this.rule = MergeRule.newest,
    this.addNew = true,
    this.delete = true,
    this.details = true,
    this.annotations = true,
    this.midi = true,
    this.groups = true,
    this.notes = true,
    this.audio = AudioMode.transfer,
  });

  factory PlannerOptions.of(SyncOptions o) => PlannerOptions(
    direction: o.direction,
    rule: !o.mirrors
        ? MergeRule.newest
        : o.direction == SyncDirection.toOther
        ? MergeRule.alwaysThis
        : MergeRule.alwaysOther,
    delete: o.delete,
    annotations: o.annotations,
    audio: o.audio ? AudioMode.transfer : AudioMode.ignore,
  );

  final SyncDirection direction;
  final MergeRule rule;
  final bool addNew;
  final bool delete;
  final bool details;
  final bool annotations;
  final bool midi;
  final bool groups;
  final bool notes;
  final AudioMode audio;

  PlannerOptions copyWith({
    SyncDirection? direction,
    MergeRule? rule,
    bool? addNew,
    bool? delete,
    bool? details,
    bool? annotations,
    bool? midi,
    bool? groups,
    bool? notes,
    AudioMode? audio,
  }) => PlannerOptions(
    direction: direction ?? this.direction,
    rule: rule ?? this.rule,
    addNew: addNew ?? this.addNew,
    delete: delete ?? this.delete,
    details: details ?? this.details,
    annotations: annotations ?? this.annotations,
    midi: midi ?? this.midi,
    groups: groups ?? this.groups,
    notes: notes ?? this.notes,
    audio: audio ?? this.audio,
  );
}

/// The rules between options.
abstract final class PlannerRules {
  /// Whether a sync really deletes (the option, where allowed).
  static bool deletes(PlannerOptions o) =>
      o.delete && !o.rule.asks && o.rule != MergeRule.onlyNew;

  /// Whether a sync really adds new scores (always in the asking rules,
  /// where the dialog decides).
  static bool adds(PlannerOptions o) => o.rule.asks || o.addNew;
}
