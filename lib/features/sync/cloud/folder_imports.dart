import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../local/fingerprints.dart';

/// Files dropped into a sync folder that were made into scores here, but
/// that the folder's own index may not list yet: it's written at the end
/// of a sync, which can be cancelled or fail before that. Kept by folder,
/// as content hash → the score's uid.
abstract final class FolderImports {
  static const _doc = 'cloud_imports';

  /// The file with [hash] in [folder] is a score in [library] already.
  static bool has(Library library, String folder, String hash) {
    final uid = _of(folder)[hash];
    return uid is String && library.scoreByUid(uid) != null;
  }

  /// Whether a score in [library] has the PDF with [hash], [size] bytes long.
  static Future<bool> isPdfHere(Library library, String hash, int size) async {
    if (AppStorage.root == null) return false;
    for (final s in [...library.scores]) {
      if (s.file == null || s.isItem) continue;
      final f = AppStorage.file(s.file!);
      if (f.existsSync() &&
          f.lengthSync() == size &&
          await hashFile(f) == hash) {
        return true;
      }
    }
    return false;
  }

  static void add(String folder, String hash, String uid) =>
      AppStorage.write(_doc, {
        ...?AppStorage.read(_doc),
        folder: {..._of(folder), hash: uid},
      });

  /// [folder]'s index was written: it lists them now.
  static void saved(String folder) {
    if (_of(folder).isEmpty) return;
    AppStorage.write(_doc, {...?AppStorage.read(_doc)}..remove(folder));
  }

  static Map<String, Object?> _of(String folder) =>
      ((AppStorage.read(_doc)?[folder] as Map?) ?? const {}).cast();
}
