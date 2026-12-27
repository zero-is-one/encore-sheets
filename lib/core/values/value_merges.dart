import 'package:flutter/foundation.dart';

import '../storage/app_storage.dart';
import 'value_vocab.dart';

/// Values made one: every score that had one of [from] got [into].
class ValueMerge {
  const ValueMerge({
    required this.kind,
    required this.library,
    required this.from,
    required this.into,
    required this.count,
    required this.before,
  });

  final ValueKind kind;

  /// Uid of the library whose scores changed.
  final String library;
  final List<String> from;
  final String into;

  /// How many scores changed, not counting those in the Trash.
  final int count;

  /// Each changed score's values before, by score uid.
  final Map<String, List<String>> before;

  static ValueMerge? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = ValueKind.values.asNameMap()[j['kind']];
    final into = j['into'];
    if (kind == null || into is! String) return null;
    return ValueMerge(
      kind: kind,
      library: '${j['library'] ?? ''}',
      from: _strings(j['from']),
      into: into,
      count: j['count'] as int? ?? 0,
      before: {
        for (final e in ((j['before'] as Map?) ?? const {}).entries)
          '${e.key}': _strings(e.value),
      },
    );
  }

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'library': library,
    'from': from,
    'into': into,
    'count': count,
    'before': before,
  };
}

List<String> _strings(Object? j) => [
  if (j is List)
    for (final v in j) '$v',
];

/// Values of one field marked as not the same.
typedef ApartValues = ({ValueKind kind, List<String> values});

/// The merges made in the Fields window, to undo later, and the
/// look-alikes marked as not the same (`value-merges.json`). They stay on
/// this device and in its backups; sync doesn't carry them.
class ValueMerges extends ChangeNotifier {
  ValueMerges._();

  static final shared = ValueMerges._();

  static const _doc = 'value-merges';

  /// How many merges are kept: each has every changed score's old values.
  static const keep = 30;

  final List<ValueMerge> _merges = [];
  final List<ApartValues> _apart = [];

  /// Library [uid]'s merges, newest first.
  List<ValueMerge> of(String uid) => [
    for (final m in _merges)
      if (m.library == uid) m,
  ];

  /// Newest first.
  List<ApartValues> get apart => List.unmodifiable(_apart);

  void add(ValueMerge m) {
    _merges.insert(0, m);
    if (_merges.length > keep) _merges.removeRange(keep, _merges.length);
    _save();
  }

  void remove(ValueMerge m) {
    if (_merges.remove(m)) _save();
  }

  bool has(ValueMerge m) => _merges.contains(m);

  /// Whether a later merge took [m]'s name away, so that one has to be
  /// undone first.
  bool isCovered(ValueMerge m) => _merges
      .take(_merges.indexOf(m).clamp(0, _merges.length))
      .any(
        (o) =>
            o.library == m.library &&
            o.kind == m.kind &&
            o.from.contains(m.into),
      );

  /// Never suggests [values] together again.
  ApartValues setApart(ValueKind kind, List<String> values) {
    final a = (kind: kind, values: values);
    _apart.insert(0, a);
    _save();
    return a;
  }

  void askAgain(ApartValues a) {
    if (_apart.remove(a)) _save();
  }

  bool areApart(ValueKind kind, String a, String b) => _apart.any(
    (x) => x.kind == kind && x.values.contains(a) && x.values.contains(b),
  );

  /// Score [from] is now known as [to].
  void renameUid(String from, String to) {
    var any = false;
    for (final m in _merges) {
      final had = m.before.remove(from);
      if (had == null) continue;
      m.before[to] = had;
      any = true;
    }
    if (any) _save();
  }

  /// Reads `value-merges.json` (at launch, and after a restore).
  void load() {
    final j = AppStorage.read(_doc) ?? const {};
    _merges
      ..clear()
      ..addAll([
        if (j['merges'] case final List<Object?> list)
          for (final m in list) ?ValueMerge.fromJson(m),
      ]);
    _apart
      ..clear()
      ..addAll([
        if (j['apart'] case final List<Object?> list)
          for (final a in list)
            if (a is Map)
              if (ValueKind.values.asNameMap()[a['kind']] case final kind?)
                (kind: kind, values: _strings(a['values'])),
      ]);
    notifyListeners();
  }

  void _save() {
    AppStorage.write(_doc, {
      'merges': [for (final m in _merges) m.toJson()],
      'apart': [
        for (final a in _apart) {'kind': a.kind.name, 'values': a.values},
      ],
    });
    notifyListeners();
  }
}
