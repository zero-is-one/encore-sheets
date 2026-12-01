import 'package:material_ui/material_ui.dart';

import '../../../core/storage/app_storage.dart';

/// What the reader's search popover remembers between uses: the last few
/// searches (newest first) and the height its bottom edge was dragged to.
/// Saved to `searches.json`.
class RecentSearches extends ChangeNotifier {
  RecentSearches._();

  static final shared = RecentSearches._().._load();

  /// Searches kept.
  static const keep = 10;

  final List<String> _queries = [];

  /// Newest first.
  List<String> get queries => List.unmodifiable(_queries);

  /// The popover's height after a drag; null until the first drag (it then
  /// reaches down to the keyboard or the bottom of the screen).
  double? height;

  void _load() {
    final j = AppStorage.read('searches');
    if (j == null) return;
    _queries.addAll([...?(j['recent'] as List?)?.whereType<String>()]);
    height = (j['height'] as num?)?.toDouble();
  }

  void _save() {
    AppStorage.write('searches', {'recent': _queries, 'height': height});
    notifyListeners();
  }

  /// Puts [query] first (once, matched without case); blanks are ignored.
  void add(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    _queries
      ..removeWhere((e) => e.toLowerCase() == q.toLowerCase())
      ..insert(0, q);
    if (_queries.length > keep) _queries.removeRange(keep, _queries.length);
    _save();
  }

  void remove(String query) {
    if (_queries.remove(query)) _save();
  }

  void clear() {
    if (_queries.isEmpty) return;
    _queries.clear();
    _save();
  }

  void setHeight(double? value) {
    height = value;
    _save();
  }
}
