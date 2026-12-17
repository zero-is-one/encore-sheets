/// An exception for something that can go wrong without a bug in the app:
/// a service that's down, a damaged file, a refused sign-in. Messages for
/// these don't offer to report a problem.
abstract interface class KnownProblem implements Exception {}
