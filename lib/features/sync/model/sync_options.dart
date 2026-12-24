/// Which side a sync may change.
enum SyncDirection {
  /// Only the other side changes (it's made to match this one).
  toOther,

  /// Only this device changes.
  toThis,

  /// Both may change.
  twoWay,
}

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

/// Where a sync's options apply: each mode keeps its own.
enum SyncMode { device, cloud, backup }

/// Everything a sync can be told: direction, what to compare, how to
/// settle differences. Rules between the options ([SyncRules]) are applied
/// wherever they're shown or used.
class SyncOptions {
  const SyncOptions({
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
    this.audioOn = AudioMode.transfer,
    this.keepScreenOn = true,
    this.onlyDifferences = false,
    this.checkChanged = false,
    this.searchNew = false,
  });

  factory SyncOptions.fromJson(Map<String, Object?> j, {SyncOptions? base}) {
    final d = base ?? const SyncOptions();
    bool b(String k, bool v) => j[k] as bool? ?? v;
    return SyncOptions(
      direction:
          SyncDirection.values.asNameMap()[j['direction']] ?? d.direction,
      rule: MergeRule.values.asNameMap()[j['rule']] ?? d.rule,
      addNew: b('addNew', d.addNew),
      delete: b('delete', d.delete),
      details: b('details', d.details),
      annotations: b('annotations', d.annotations),
      midi: b('midi', d.midi),
      groups: b('groups', d.groups),
      notes: b('notes', d.notes),
      audio: AudioMode.values.asNameMap()[j['audio']] ?? d.audio,
      audioOn: AudioMode.values.asNameMap()[j['audioOn']] ?? d.audioOn,
      keepScreenOn: b('keepScreenOn', d.keepScreenOn),
      onlyDifferences: b('onlyDifferences', d.onlyDifferences),
      checkChanged: b('checkChanged', d.checkChanged),
      searchNew: b('searchNew', d.searchNew),
    );
  }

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

  /// What [audio] was before it was turned off.
  final AudioMode audioOn;
  final bool keepScreenOn;
  final bool onlyDifferences;
  final bool checkChanged;
  final bool searchNew;

  SyncOptions copyWith({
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
    bool? keepScreenOn,
    bool? onlyDifferences,
    bool? checkChanged,
    bool? searchNew,
  }) => SyncOptions(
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
    audioOn: this.audio == AudioMode.ignore ? audioOn : this.audio,
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    onlyDifferences: onlyDifferences ?? this.onlyDifferences,
    checkChanged: checkChanged ?? this.checkChanged,
    searchNew: searchNew ?? this.searchNew,
  );

  Map<String, Object?> toJson() => {
    'direction': direction.name,
    'rule': rule.name,
    'addNew': addNew,
    'delete': delete,
    'details': details,
    'annotations': annotations,
    'midi': midi,
    'groups': groups,
    'notes': notes,
    'audio': audio.name,
    'audioOn': audioOn.name,
    'keepScreenOn': keepScreenOn,
    'onlyDifferences': onlyDifferences,
    'checkChanged': checkChanged,
    'searchNew': searchNew,
  };
}

/// The rules between options, the same wherever options are shown or used.
abstract final class SyncRules {
  /// "Add new scores" and "Delete scores" show: not in the asking rules,
  /// where the dialog decides each case.
  static bool showsAddDelete(SyncOptions o) => !o.rule.asks;

  /// "Delete scores" can be on: not for "only add new".
  static bool deleteAllowed(SyncOptions o) =>
      showsAddDelete(o) && o.rule != MergeRule.onlyNew;

  /// Whether a sync really deletes (the option, where allowed).
  static bool deletes(SyncOptions o) => o.delete && deleteAllowed(o);

  /// Whether a sync really adds new scores (always in the asking rules,
  /// where the dialog decides).
  static bool adds(SyncOptions o) => o.rule.asks || o.addNew;

  /// "Search for new files" can be on: two-way only.
  static bool searchNewAllowed(SyncOptions o) =>
      o.direction == SyncDirection.twoWay;

  /// [o] with [direction], the merge rule turned to fit so the default
  /// does the obvious thing.
  static SyncOptions withDirection(SyncOptions o, SyncDirection direction) {
    final rule = switch ((direction, o.rule)) {
      (SyncDirection.toOther, MergeRule.newest) => MergeRule.alwaysThis,
      (SyncDirection.toThis, MergeRule.newest) => MergeRule.alwaysOther,
      (SyncDirection.toOther, MergeRule.alwaysOther) => MergeRule.alwaysThis,
      (SyncDirection.toThis, MergeRule.alwaysThis) => MergeRule.alwaysOther,
      (SyncDirection.twoWay, MergeRule.alwaysThis || MergeRule.alwaysOther) =>
        MergeRule.newest,
      _ => o.rule,
    };
    return o.copyWith(
      direction: direction,
      rule: rule,
      searchNew: direction == SyncDirection.twoWay ? o.searchNew : false,
    );
  }

  /// What a sync in [mode] runs with: [o] with the fixed parts of the mode
  /// applied (a backup only ever updates this device).
  static SyncOptions effective(SyncOptions o, SyncMode mode) => switch (mode) {
    SyncMode.backup =>
      o.direction == SyncDirection.toThis
          ? o.copyWith(checkChanged: false, searchNew: false)
          : withDirection(
              o,
              SyncDirection.toThis,
            ).copyWith(checkChanged: false, searchNew: false),
    SyncMode.device => o.copyWith(checkChanged: false, searchNew: false),
    SyncMode.cloud => searchNewAllowed(o) ? o : o.copyWith(searchNew: false),
  };

  /// The defaults for [mode]: both ways with another device or a folder; a
  /// backup only brings in what's missing or newer. A mode with options
  /// saved keeps those (`SyncPrefs`).
  static SyncOptions defaults(SyncMode mode) => switch (mode) {
    SyncMode.backup => const SyncOptions(
      direction: SyncDirection.toThis,
      delete: false,
    ),
    _ => const SyncOptions(),
  };
}
