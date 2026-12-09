import 'package:flutter/foundation.dart';

import 'value_match.dart';

/// The values picked lately on this device, per field (newest first),
/// saved with the preferences. The values fields offer them first.
class RecentValues extends ChangeNotifier {
  RecentValues._();
  static final shared = RecentValues._();

  /// How many each field keeps.
  static const keep = 8;

  final Map<String, List<String>> _byField = {};

  /// [field]'s recent values, newest first.
  List<String> of(String field) => List.unmodifiable(_byField[field] ?? []);

  /// Puts [value] first in [field]'s recent values.
  void used(String field, String value) {
    final list = _byField.putIfAbsent(field, () => [])
      ..removeWhere((v) => sameValue(v, value))
      ..insert(0, value.trim());
    if (list.length > keep) list.removeRange(keep, list.length);
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    for (final e in _byField.entries) e.key: e.value,
  };

  void fromJson(Map<String, Object?> j) {
    _byField
      ..clear()
      ..addAll({
        for (final e in j.entries)
          if (e.value case final List<Object?> list)
            e.key: [for (final v in list.take(keep)) ?v?.toString()],
      });
    notifyListeners();
  }
}
