part of 'library.dart';

/// Scores whose PDF is still downloading from a restore ([PendingFiles]).
abstract final class ArrivingScores {
  /// [s]'s PDF is on its way: not missing, only not here yet.
  static bool has(Score s) =>
      PendingFiles.shared.isNotEmpty &&
      PendingFiles.shared.contains(_fileOf(s)) &&
      Library.isMissing(s);

  /// Downloads [s]'s PDF next.
  static void hurry(Score s) {
    if (_fileOf(s) case final f?) PendingFiles.shared.request(f);
  }

  /// The file at [path] (in the library folder) has just come: its text
  /// can be read for search.
  static void arrived(String path) {
    _Files.invalidate(path);
    for (final s in Library.shared.scores) {
      if (_fileOf(s) == path) Library.documentChanged?.call(s.id);
    }
  }
}
