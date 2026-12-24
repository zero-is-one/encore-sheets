/// Which side a sync may change.
enum SyncDirection {
  /// The other side is made to match this one.
  toOther,

  /// This device is made to match the other side.
  toThis,

  /// Both change: the newest change wins.
  twoWay,
}

/// Where a sync's options apply: each mode keeps its own.
enum SyncMode { device, cloud, backup }

/// Everything a sync can be told. There's little of it, on purpose: how
/// differences are settled goes by [direction] alone.
class SyncOptions {
  const SyncOptions({
    this.direction = SyncDirection.twoWay,
    this.delete = true,
    this.annotations = true,
    this.audio = true,
    this.checkChanged = false,
    this.searchNew = false,
    this.merges = false,
    this.doesMore = false,
  });

  /// As saved. Older versions of the app could be told more: whatever of
  /// that isn't there any more is turned into the option that deletes and
  /// replaces the least, and if that's still more than before, the user is
  /// asked first ([doesMore]).
  factory SyncOptions.fromJson(Map<String, Object?> j, {SyncOptions? base}) {
    final d = base ?? const SyncOptions();
    bool b(String k, bool v) => j[k] as bool? ?? v;
    final direction =
        SyncDirection.values.asNameMap()[j['direction']] ?? d.direction;
    final old = j['v'] == null && j.isNotEmpty;
    final rule = old ? j['rule'] as String? ?? 'newest' : null;
    // Who deleted only when asked, or never, goes on so.
    final deleted = !const {'ask', 'onlyNew', 'onlyNewAsk'}.contains(rule);
    return SyncOptions(
      direction: d.merges ? d.direction : direction,
      delete: !d.merges && deleted && b('delete', d.delete),
      annotations: b('annotations', d.annotations),
      audio: switch (j['audio']) {
        final bool on => on,
        // "Settings, not the files" was the other one.
        final String mode => mode == 'transfer',
        _ => d.audio,
      },
      checkChanged: b('checkChanged', d.checkChanged),
      searchNew: b('searchNew', d.searchNew),
      merges: d.merges,
      doesMore: old
          ? !_same(rule!, direction, merges: d.merges) ||
                const [
                  'addNew',
                  'details',
                  'midi',
                  'groups',
                  'notes',
                ].any((k) => j[k] == false)
          : b('doesMore', false),
    );
  }

  /// Whether [direction] alone does now what it did with [rule], or less.
  static bool _same(
    String rule,
    SyncDirection direction, {
    required bool merges,
  }) => switch (direction) {
    _ when merges => rule == 'newest' || rule == 'alwaysOther',
    SyncDirection.twoWay => rule == 'newest',
    SyncDirection.toOther => rule == 'alwaysThis',
    SyncDirection.toThis => rule == 'alwaysOther',
  };

  final SyncDirection direction;

  /// Scores, setlists and the like that were deleted go on the other side
  /// too; one way, so does what the side to match doesn't have.
  final bool delete;
  final bool annotations;

  /// Linked tracks, with their files.
  final bool audio;
  final bool checkChanged;
  final bool searchNew;

  /// Only this device changes, but it isn't made to match: it takes what's
  /// new or newer (a backup).
  final bool merges;

  /// These came from an older version's options and do more than those did:
  /// the user is asked before the first sync.
  final bool doesMore;

  /// One side is made to match the other, whatever is newer.
  bool get mirrors => direction != SyncDirection.twoWay && !merges;

  SyncOptions copyWith({
    SyncDirection? direction,
    bool? delete,
    bool? annotations,
    bool? audio,
    bool? checkChanged,
    bool? searchNew,
    bool? doesMore,
  }) => SyncOptions(
    direction: direction ?? this.direction,
    delete: delete ?? this.delete,
    annotations: annotations ?? this.annotations,
    audio: audio ?? this.audio,
    checkChanged: checkChanged ?? this.checkChanged,
    searchNew: searchNew ?? this.searchNew,
    merges: merges,
    doesMore: doesMore ?? this.doesMore,
  );

  Map<String, Object?> toJson() => {
    'v': 2,
    'direction': direction.name,
    'delete': delete,
    'annotations': annotations,
    'audio': audio,
    'checkChanged': checkChanged,
    'searchNew': searchNew,
    if (doesMore) 'doesMore': true,
  };
}

/// The rules between options, the same wherever options are shown or used.
abstract final class SyncRules {
  /// "Search for new files" can be on: two-way only.
  static bool searchNewAllowed(SyncOptions o) =>
      o.direction == SyncDirection.twoWay;

  /// What a sync in [mode] runs with: [o] with the fixed parts of the mode
  /// applied.
  static SyncOptions effective(SyncOptions o, SyncMode mode) =>
      mode == SyncMode.cloud
      ? (searchNewAllowed(o) ? o : o.copyWith(searchNew: false))
      : o.copyWith(checkChanged: false, searchNew: false);

  /// The defaults for [mode]: both ways with another device or a folder; a
  /// backup only brings in what's missing or newer. A mode with options
  /// saved keeps those (`SyncPrefs`).
  static SyncOptions defaults(SyncMode mode) => switch (mode) {
    SyncMode.backup => const SyncOptions(
      direction: SyncDirection.toThis,
      delete: false,
      merges: true,
    ),
    _ => const SyncOptions(),
  };
}
