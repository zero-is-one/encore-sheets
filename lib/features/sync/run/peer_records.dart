import '../../../core/storage/app_storage.dart';

/// What this device remembers of each peer it synced with
/// (`sync_peers.json`): its name, when they last synced, how many scores
/// it had then, and the setting chosen for it (a folder, an address).
abstract final class PeerRecords {
  static const _doc = 'sync_peers';

  static Map<String, Object?> _all() => {...?AppStorage.read(_doc)};

  /// The record for [peerId], if any.
  static Map<String, Object?>? of(String peerId) =>
      (_all()[peerId] as Map?)?.cast();

  /// When this device last synced with [peerId].
  static DateTime? lastSync(String peerId) =>
      DateTime.tryParse(of(peerId)?['at'] as String? ?? '');

  /// Records a finished sync with [peerId] ([name]): one-way syncs record
  /// only that it happened, two-way ones the score count too.
  static void synced(
    String peerId, {
    required String name,
    required int scores,
    required bool twoWay,
  }) {
    final all = _all();
    final old = (all[peerId] as Map?)?.cast<String, Object?>() ?? const {};
    all[peerId] = {
      ...old,
      'name': name,
      'at': DateTime.now().toIso8601String(),
      if (twoWay) 'scores': scores,
    };
    AppStorage.write(_doc, all);
  }

  /// Every peer, most recently synced first.
  static List<({String id, String name, DateTime? at})> get all {
    final out = [
      for (final e in _all().entries)
        if (e.value case final Map<Object?, Object?> m)
          (
            id: e.key,
            name: m['name'] as String? ?? '',
            at: DateTime.tryParse(m['at'] as String? ?? ''),
          ),
    ];
    out.sort(
      (a, b) => (b.at ?? DateTime(1970)).compareTo(a.at ?? DateTime(1970)),
    );
    return out;
  }
}
