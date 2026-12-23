import 'dart:io';

import 'app_storage.dart';

/// A mark in the library folder that comes in with a library put in place
/// of another one (a restore, a recovery), and goes once it has been opened
/// and saved: what a library needs then is done at the next launch when the
/// app is closed before.
abstract final class LibraryArrival {
  static const fileName = 'arrived.json';

  static File get _file => AppStorage.file(fileName);

  /// The library in place is yet to be opened for the first time.
  static bool get isHere => AppStorage.persistent && _file.existsSync();

  /// Leaves the mark, for a library put in place some other way.
  static void leave() => _file.writeAsStringSync('{}', flush: true);

  static void done() {
    try {
      if (_file.existsSync()) _file.deleteSync();
    } on FileSystemException {
      // Done again at the next launch.
    }
  }
}
