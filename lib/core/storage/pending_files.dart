import 'package:flutter/foundation.dart';

/// Library files still on their way: a restore from the cloud opens the
/// library first and downloads its PDFs and recordings after. A score
/// whose PDF is one of them shows that it's downloading, not missing, and
/// [request]s it ahead of the others. No backup is made meanwhile (it
/// would lack them), and sync leaves those files alone.
class PendingFiles extends ChangeNotifier {
  PendingFiles();

  static final shared = PendingFiles();

  final _paths = <String>{};
  String? _wanted;

  bool get isEmpty => _paths.isEmpty;
  bool get isNotEmpty => _paths.isNotEmpty;

  /// The files as they are now.
  Set<String> get paths => {..._paths};

  bool contains(String? relative) => _paths.contains(relative);

  /// The file asked for last, if it's still on its way.
  String? get wanted => _paths.contains(_wanted) ? _wanted : null;

  /// Downloads [relative] next.
  void request(String relative) => _wanted = relative;

  void replace(Iterable<String> paths) {
    _paths
      ..clear()
      ..addAll(paths);
    notifyListeners();
  }

  void done(String relative) {
    if (_paths.remove(relative)) notifyListeners();
  }
}
