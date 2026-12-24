import 'dart:io';

import '../../../core/storage/app_storage.dart';
import '../local/fingerprints.dart';
import '../model/snapshot.dart';

/// Files received during a sync, kept by hash until the changes are made
/// (beside the library folder, so a backup never holds them). Files
/// already received survive an interrupted sync and are reused by the
/// next one with the same peer.
class Staging {
  Staging(String peerId) : _dir = _dirFor(peerId);

  final Directory? _dir;

  static Directory? _dirFor(String peerId) {
    final root = AppStorage.root;
    if (root == null) return null;
    final safe = peerId.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');
    return Directory(
      '${root.parent.path}${Platform.pathSeparator}$_folder'
      '${Platform.pathSeparator}$safe',
    );
  }

  /// Whether [f] was received by a sync, to be put in the library.
  static bool has(File f) =>
      f.parent.parent.path.endsWith('${Platform.pathSeparator}$_folder');

  static const _folder = 'sync-staging';

  /// Where file [hash] is (or goes).
  File? fileFor(String hash) =>
      _dir == null ? null : File('${_dir.path}${Platform.pathSeparator}$hash');

  /// The staged file for [ref], if it's complete and intact.
  Future<File?> ready(FileRef ref) async {
    final f = fileFor(ref.hash);
    if (f == null || !f.existsSync() || f.lengthSync() != ref.size) {
      return null;
    }
    return await hashFile(f) == ref.hash ? f : null;
  }

  /// Receives [ref] with [fetch] into a temporary file, checks it and
  /// keeps it. Throws if what arrived isn't the file.
  Future<File> receive(
    FileRef ref,
    Future<void> Function(File dest) fetch,
  ) async {
    final f = fileFor(ref.hash);
    if (f == null) throw StateError('Nothing is saved on this device');
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.part');
    if (tmp.existsSync()) await tmp.delete();
    await fetch(tmp);
    if (await hashFile(tmp) != ref.hash) {
      await tmp.delete();
      throw const FileSystemException('A file arrived damaged');
    }
    if (f.existsSync()) await f.delete();
    return tmp.rename(f.path);
  }

  /// Forgets every staged file (after a successful sync).
  Future<void> clear() async {
    final d = _dir;
    if (d != null && d.existsSync()) await d.delete(recursive: true);
  }
}
