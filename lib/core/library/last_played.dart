import '../models/score.dart';
import '../storage/app_storage.dart';
import 'library.dart';

/// When each score was last read as a piece of a setlist (`played.json`, by
/// score id). Kept apart from [Score.openedAt]: a setlist's pieces stay out
/// of the recents.
abstract final class LastPlayed {
  static const _doc = 'played';

  static Map<String, Object?> _saved() => AppStorage.read(_doc) ?? const {};

  /// Score [id] of [library] is being read in a setlist.
  static void inSetlist(Library library, int id) => AppStorage.write(_doc, {
    for (final MapEntry(:key, :value) in _saved().entries)
      if (int.tryParse(key) case final i? when library.tryById(i) != null)
        key: value,
    '$id': DateTime.now().toIso8601String(),
  });

  /// Gives when a score was last read, on its own or in a setlist; null
  /// for one never opened.
  static DateTime? Function(Score s) lookUp() {
    final saved = _saved();
    return (s) {
      final own = s.openedAt;
      final at = DateTime.tryParse(saved['${s.id}'] as String? ?? '');
      if (own == null || at == null) return own ?? at;
      return at.isAfter(own) ? at : own;
    };
  }
}
