import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart' show CouldNotRollBackException;
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart' show SqlError, SqliteException;

/// Whether [e], thrown by a save, means the device's storage is full.
/// [windows] and [apple] tell whose error codes a file's error holds
/// (this device's if null).
bool isStorageFull(Object e, {bool? windows, bool? apple}) => switch (e) {
  DriftRemoteException(:final remoteCause) => isStorageFull(
    remoteCause,
    windows: windows,
    apple: apple,
  ),
  // SQLite rolls back by itself when the disk fills up, so Drift's own
  // ROLLBACK after it fails as well: what matters is the first error.
  CouldNotRollBackException(:final cause) => isStorageFull(
    cause,
    windows: windows,
    apple: apple,
  ),
  SqliteException(:final resultCode) => resultCode == SqlError.SQLITE_FULL,
  FileSystemException(osError: OSError(:final errorCode)) =>
    windows ?? Platform.isWindows
        // HANDLE_DISK_FULL, DISK_FULL, DISK_RESOURCES_EXHAUSTED,
        // DISK_QUOTA_EXCEEDED.
        ? const {39, 112, 314, 1295}.contains(errorCode)
        // ENOSPC, and EDQUOT (numbered differently on Apple and Linux).
        : errorCode == 28 ||
              errorCode ==
                  (apple ?? (Platform.isIOS || Platform.isMacOS) ? 69 : 122),
  _ => false,
};

typedef _DiskFreeC = Int32 Function(
  Pointer<Utf16>,
  Pointer<Uint64>,
  Pointer<Uint64>,
  Pointer<Uint64>,
);
typedef _DiskFree = int Function(
  Pointer<Utf16>,
  Pointer<Uint64>,
  Pointer<Uint64>,
  Pointer<Uint64>,
);
typedef _StatC = Int32 Function(Pointer<Utf8>, Pointer<Void>);
typedef _Stat = int Function(Pointer<Utf8>, Pointer<Void>);

/// The start of `struct statvfs64` on Android and Linux.
final class _StatLinux extends Struct {
  @UnsignedLong()
  external int blockSize;
  @UnsignedLong()
  external int fragment;
  @Uint64()
  external int blocks;
  @Uint64()
  external int free;
  @Uint64()
  external int available;
}

/// The start of `struct statvfs` on iOS and macOS.
final class _StatApple extends Struct {
  @UnsignedLong()
  external int blockSize;
  @UnsignedLong()
  external int fragment;
  @Uint32()
  external int blocks;
  @Uint32()
  external int free;
  @Uint32()
  external int available;
}

/// How much room is left where a file would go, asked of the system's own
/// C library, so there's no native code of ours to it.
abstract final class DiskSpace {
  /// Stands in for the system (tests).
  @visibleForTesting
  static int? Function(String path)? fake;

  /// Free bytes for this app at [path] (which needn't exist yet); null when
  /// that can't be read. Off this isolate: a network folder may be slow.
  static Future<int?> freeAt(String path) async {
    if (fake case final f?) return f(path);
    try {
      return await Isolate.run(() => _read(path));
    } on Object catch (e) {
      debugPrint('Could not read the free space: $e');
      return null;
    }
  }

  static int? _read(String path) {
    var dir = Directory(path);
    while (!dir.existsSync()) {
      final up = dir.parent;
      if (up.path == dir.path) return null;
      dir = up;
    }
    return using((arena) {
      if (Platform.isWindows) {
        final read = DynamicLibrary.open('kernel32.dll')
            .lookupFunction<_DiskFreeC, _DiskFree>('GetDiskFreeSpaceExW');
        final out = arena<Uint64>(3);
        // A network share needs the backslash at the end.
        final at = dir.path.replaceAll('/', r'\');
        final name = at.endsWith(r'\') ? at : '$at\\';
        final ok = read(
          name.toNativeUtf16(allocator: arena),
          out,
          out + 1,
          out + 2,
        );
        return ok == 0 ? null : out.value;
      }
      final apple = Platform.isIOS || Platform.isMacOS;
      final read = DynamicLibrary.process().lookupFunction<_StatC, _Stat>(
        apple ? 'statvfs' : 'statvfs64',
      );
      // More than the whole struct takes on any of them.
      final out = arena<Uint8>(512);
      final name = dir.path.toNativeUtf8(allocator: arena);
      if (read(name, out.cast()) != 0) return null;
      if (apple) {
        final s = out.cast<_StatApple>().ref;
        return s.available * s.fragment;
      }
      final s = out.cast<_StatLinux>().ref;
      return s.available * s.fragment;
    });
  }

  /// Whether deleting at [a] can make room at [b]: not from one drive to
  /// another (Windows, where the backups folder can be anywhere).
  static bool sameDrive(String a, String b) {
    if (!Platform.isWindows) return true;
    String root(String p) {
      final at = p.replaceAll('/', r'\').toLowerCase();
      if (!at.startsWith(r'\\')) return at.split(r'\').first;
      return at.split(r'\').take(4).join(r'\');
    }

    return root(a) == root(b);
  }
}
