/// An exception for something that can go wrong without a bug in the app:
/// a service that's down, a damaged file, a refused sign-in. Messages for
/// these don't offer to report a problem.
abstract interface class KnownProblem implements Exception {}

/// The backup (or the library itself, when an older version of the app was
/// installed over a newer) was made by a newer version of the app.
class BackupTooNew implements KnownProblem {
  const BackupTooNew();
}

/// The library was replaced (a restore) by the time something begun on it
/// (an import, a page edit) was to be put in.
class LibraryGone implements KnownProblem {
  const LibraryGone();

  @override
  String toString() => 'LibraryGone: another library was put in place';
}
