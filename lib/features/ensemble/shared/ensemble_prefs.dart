import '../../../core/storage/app_storage.dart';

/// What everyone in a session reads.
enum EnsembleReads {
  /// The leader's scores, sent to each player for the session.
  leaders,

  /// Each player's own copy or part.
  own,
}

/// What this device chose last in Ensemble (`ensemble.json`): how it leads,
/// and the pairs of scores whose pages it follows though the PDFs differ.
class EnsemblePrefs {
  EnsemblePrefs();

  factory EnsemblePrefs.load() =>
      EnsemblePrefs.fromJson(AppStorage.read(_doc) ?? const {});

  factory EnsemblePrefs.fromJson(Map<String, Object?> j) => EnsemblePrefs()
    ..reads =
        EnsembleReads.values.asNameMap()[j['reads']] ?? EnsembleReads.leaders
    ..markings = j['markings'] != false
    ..keep = j['keep'] == true
    .._pairs.addAll(((j['follow'] as List?) ?? const []).whereType<String>());

  static const _doc = 'ensemble';

  /// Asked before leading, with the last answer selected.
  EnsembleReads reads = EnsembleReads.leaders;

  /// The leader's ink goes with the scores.
  bool markings = true;

  /// Players may keep the scores when the session ends.
  bool keep = false;

  final Set<String> _pairs = {};

  static String _pair(String mine, String leaders) => '$mine|$leaders';

  /// Follow pages anyway: this device's score [mine] follows the leader's
  /// [leaders] (uids) page by page, whatever its PDF.
  bool followsAnyway(String mine, String leaders) =>
      _pairs.contains(_pair(mine, leaders));

  void followAnyway(String mine, String leaders) {
    _pairs.add(_pair(mine, leaders));
    save();
  }

  Map<String, Object?> toJson() => {
    'reads': reads.name,
    'markings': markings,
    'keep': keep,
    'follow': [..._pairs],
  };

  void save() => AppStorage.write(_doc, toJson());
}
