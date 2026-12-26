import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';

/// A cloud folder in memory that can fail, or hold downloads of PDFs
/// back, when told to.
class MemoryDrive extends SyncDrive {
  final files = <String, ({Uint8List bytes, DateTime at})>{};

  /// Paths with a second file of the same name, as Google Drive allows.
  final twins = <String>{};

  /// Paths written, in order.
  final uploads = <String>[];

  /// The storage is full after this many more writes.
  int? failAfter;

  /// How many bytes it holds.
  int? capacity;

  /// Called with the path of each file put in.
  void Function(String path)? onWritten;

  /// Called with the path of each file on its way, before it's read.
  void Function(String path)? uploading;

  /// Thrown by everything.
  Object? error;

  bool _held = false;
  Completer<void> _go = Completer();

  /// Holds back the downloads that come after the library is open.
  set hold(bool value) {
    _held = value;
    _listed = false;
    _go = Completer();
  }

  void release() {
    _held = false;
    _go.complete();
  }

  void put(String path, String text, DateTime at) =>
      files[path] = (bytes: utf8.encode(text), at: at);

  void _check() {
    if (error case final e?) throw e;
  }

  @override
  Future<bool> prepare() async {
    _check();
    // The second connection of a restore: the one for its PDFs.
    if (_held && files.isNotEmpty && _listed) await _go.future;
    _listed = false;
    return false;
  }

  bool _listed = false;

  @override
  Future<List<DriveItem>> listAll() async {
    _check();
    _listed = _held;
    return [
      for (final e in files.entries)
        DriveItem(
          path: e.key,
          size: e.value.bytes.length,
          modified: e.value.at,
        ),
    ];
  }

  @override
  Future<DriveItem?> stat(String path) async => switch (files[path]) {
    final f? => DriveItem(path: path, size: f.bytes.length),
    null => null,
  };

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) async =>
      switch (files[path]) {
        final f? => (bytes: f.bytes, rev: ''),
        null => null,
      };

  @override
  Future<void> download(String path, File dest) async {
    _check();
    final f = files[path];
    if (f == null) {
      throw const DriveError(DriveProblem.status, status: 404);
    }
    await dest.writeAsBytes(f.bytes);
  }

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) async {
    _check();
    if (failAfter case final n?) {
      if (n == 0) throw const DriveError(DriveProblem.full);
      failAfter = n - 1;
    }
    final used = files.values.fold(0, (sum, f) => sum + f.bytes.length);
    if (used + bytes.length > (capacity ?? double.infinity)) {
      throw const DriveError(DriveProblem.full);
    }
    uploads.add(path);
    files[path] = (bytes: bytes, at: DateTime.now());
    onWritten?.call(path);
    return '';
  }

  @override
  Future<String> upload(String path, File source) async {
    uploading?.call(path);
    return write(path, await source.readAsBytes());
  }

  @override
  Future<void> delete(String path) async {
    if (!twins.remove(path)) files.remove(path);
  }

  @override
  Future<void> deleteAll(String path) async {
    twins.remove(path);
    files.remove(path);
  }

  @override
  Future<void> move(String from, String to) async =>
      files[to] = files.remove(from)!;
}
