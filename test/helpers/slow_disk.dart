import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// A disk on which the file called [name] isn't replaced until [go]: neither
/// renamed over, nor, when it's [open] (Windows doesn't rename over it
/// then), written over.
final class SlowDisk extends IOOverrides {
  SlowDisk(this.name, {this.open = false});

  final String name;
  final bool open;
  final _reached = Completer<void>();
  final _go = Completer<void>();

  /// Done once the file is about to be replaced.
  Future<void> get reached => _reached.future;

  void go() => _go.complete();

  Future<T> run<T>(Future<T> Function() body) =>
      IOOverrides.runWithIOOverrides(body, this);

  Future<void> _wait() {
    if (!_reached.isCompleted) _reached.complete();
    return _go.future;
  }

  bool _is(String path) => path.split(RegExp(r'[/\\]')).last == name;

  @override
  File createFile(String path) => _SlowFile(super.createFile(path), this);
}

class _SlowFile implements File {
  _SlowFile(this._file, this._disk);

  final File _file;
  final SlowDisk _disk;

  @override
  String get path => _file.path;

  @override
  Directory get parent => _file.parent;

  @override
  bool existsSync() => _file.existsSync();

  @override
  void deleteSync({bool recursive = false}) => _file.deleteSync();

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) => _file.delete();

  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();

  @override
  Future<File> rename(String newPath) async {
    if (_disk._is(newPath)) {
      if (_disk.open) throw FileSystemException('In use', newPath);
      await _disk._wait();
    }
    return _file.rename(newPath);
  }

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) async {
    if (_disk._is(path)) await _disk._wait();
    return _file.writeAsBytes(bytes, mode: mode, flush: flush);
  }

  @override
  void writeAsBytesSync(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) => _file.writeAsBytesSync(bytes, mode: mode, flush: flush);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
