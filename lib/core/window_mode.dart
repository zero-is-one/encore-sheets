import 'models/score.dart';

/// Whether this copy of the app is a score window: a second reader in a
/// window of its own (`scoreWindowMain`), beside the main app. A score
/// window only reads the library: its storage drops every save
/// ([AppStorage.readOnly]), and the reader leaves out what edits
/// (annotating, metadata, import, settings, the library tools).
abstract final class WindowMode {
  static bool scoreWindow = false;

  /// Told the score and 0-based page the reader shows, each time they
  /// change (a score window passes them to its native window, for its
  /// title and to restore it).
  static void Function(Score score, int page)? onPage;
}
