import 'dart:io';
import 'dart:typed_data';

/// Runs [body] with a disk that runs out of room halfway through writing a
/// file.
Future<T> onFullDisk<T>(Future<T> Function() body) =>
    IOOverrides.runWithIOOverrides(body, _FullDisk());

final class _FullDisk extends IOOverrides {
  @override
  File createFile(String path) => _HalfWritten(super.createFile(path));
}

class _HalfWritten implements File {
  _HalfWritten(this._file);

  final File _file;

  @override
  String get path => _file.path;

  @override
  Directory get parent => _file.parent;

  @override
  bool existsSync() => _file.existsSync();

  @override
  void deleteSync({bool recursive = false}) => _file.deleteSync();

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) async {
    await _file.writeAsBytes(
      Uint8List.fromList(bytes.sublist(0, bytes.length ~/ 2)),
    );
    throw FileSystemException('No space left', path);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
