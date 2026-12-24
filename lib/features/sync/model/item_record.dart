import 'dart:math';

import 'canonical.dart';

/// What a library keeps of one small part ("item") of a score, setlist,
/// library or paper: which version it has, since when, and which versions
/// that replaced. See docs/library-sync-plan.md, "Every part settled on
/// its own".
class ItemRecord {
  const ItemRecord({
    required this.fp,
    required this.at,
    this.over = const [],
    this.order,
  });

  /// Fingerprint of the value ([fingerprintOf]); '' for one that was
  /// removed.
  final String fp;

  /// When it changed (ms since 1970, UTC).
  final int at;

  /// Fingerprints of versions this one replaced, the latest first.
  final List<String> over;

  /// The arrangement itself, for items that are one ([isOrder]).
  final List<String>? order;

  bool get gone => fp.isEmpty;

  /// How many replaced versions are remembered.
  static const _keepOver = 8;

  /// The version [fp] made [at] in place of this one.
  ItemRecord replacedBy(String fp, int at, {List<String>? order}) => ItemRecord(
    fp: fp,
    at: max(at, this.at + 1),
    over: _over(fp, [this.fp, ...over]),
    order: order,
  );

  ItemRecord copyWith({int? at, List<String>? over, List<String>? order}) =>
      ItemRecord(
        fp: fp,
        at: at ?? this.at,
        over: over ?? this.over,
        order: order ?? this.order,
      );

  static List<String> _over(String fp, Iterable<String> all) => [
    ...{...all}.where((x) => x != fp).take(_keepOver),
  ];

  bool sameAs(ItemRecord? o) =>
      o != null &&
      fp == o.fp &&
      at == o.at &&
      _sameList(over, o.over) &&
      _sameList(order ?? const [], o.order ?? const []);
}

bool _sameList(List<String> a, List<String> b) =>
    a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

/// Items by name, and their values. One that's empty isn't there.
typedef Items = Map<String, Object?>;

/// Records by item name.
typedef Records = Map<String, ItemRecord>;

/// The record of whether the thing itself is there: only kept once it was
/// deleted or came back.
const existsItem = '@';

/// Whether item [name] is an arrangement: a list of the names in it.
bool isOrder(String name) =>
    name == 'order' || name == 'corder' || name.startsWith('vorder/');

/// The fingerprint of [value], leaving out what's only there to be put
/// back (map keys that start with "~").
String fingerprintOf(Object? value) => shortKey(contentKey(_plain(value)));

Object? _plain(Object? v) => v is Map && v.keys.any((k) => '$k'.startsWith('~'))
    ? {
        for (final e in v.entries)
          if (!'${e.key}'.startsWith('~')) e.key: e.value,
      }
    : v;

/// How two versions of an item compare. [first]: the first one is taken.
/// [clash]: neither was made knowing the other, so only the dates decided.
typedef Picked = ({ItemRecord record, bool first, bool clash});

/// Chooses between two records of an item: the one made knowing the other,
/// else the later. The same whichever side works it out.
Picked pick(ItemRecord a, ItemRecord b) {
  if (a.fp == b.fp) {
    final first = _laterAlike(a, b);
    final (late, other) = first ? (a, b) : (b, a);
    return (
      record: late.copyWith(
        over: ItemRecord._over(a.fp, [...late.over, ...other.over]),
      ),
      first: first,
      clash: false,
    );
  }
  final aKnew = a.over.contains(b.fp);
  final bKnew = b.over.contains(a.fp);
  final first = aKnew != bKnew ? aKnew : _later(a, b);
  final (won, lost) = first ? (a, b) : (b, a);
  return (
    record: ItemRecord(
      fp: won.fp,
      at: won.at >= lost.at ? won.at : lost.at + 1,
      over: ItemRecord._over(won.fp, [lost.fp, ...won.over, ...lost.over]),
      order: won.order,
    ),
    first: first,
    clash: !aKnew && !bKnew,
  );
}

/// At the same moment, a value beats a removal, then the larger one wins.
bool _later(ItemRecord a, ItemRecord b) =>
    a.at != b.at ? a.at > b.at : a.fp.compareTo(b.fp) > 0;

/// As [_later], for two records of one version. An arrangement may have
/// been filled in differently on each device: made at the same moment, one
/// of them must win everywhere, or they'd take turns.
bool _laterAlike(ItemRecord a, ItemRecord b) {
  if (a.at != b.at) return a.at > b.at;
  String rest(ItemRecord r) =>
      '${(r.order ?? const []).join('\n')}\n\n${r.over.join('\n')}';
  return rest(a).compareTo(rest(b)) >= 0;
}

/// The records of [items] as they are now, from the ones kept ([old]; null
/// when there are none yet). [at]: when the part an item is in was last
/// edited. A record whose item is gone tells of its removal, unless nobody
/// removed it ([forget]). Returns [old] itself when nothing changed.
Records dated(
  Items items,
  Records? old,
  int Function(String name) at, {
  bool Function(String name, ItemRecord was)? forget,
}) {
  final out = <String, ItemRecord>{};
  var changed = old == null;
  for (final MapEntry(key: name, :value) in items.entries) {
    final was = old?[name];
    final order = isOrder(name) ? (value! as List).cast<String>() : null;
    if (was != null &&
        (order != null && was.order != null
            ? sameArrangement(renamedSlot(was.order!, order, {...order}), order)
            : was.fp == fingerprintOf(value))) {
      final grew = order != null && !_sameList(was.order ?? const [], order);
      changed |= grew;
      out[name] = grew ? was.copyWith(order: order) : was;
      continue;
    }
    changed = true;
    final fp = fingerprintOf(value);
    out[name] =
        was?.replacedBy(fp, at(name), order: order) ??
        ItemRecord(fp: fp, at: at(name), order: order);
  }
  for (final MapEntry(key: name, value: was)
      in (old ?? const <String, ItemRecord>{}).entries) {
    if (items.containsKey(name)) continue;
    if (name == existsItem || was.gone) {
      out[name] = was;
      continue;
    }
    changed = true;
    if (isOrder(name) || (forget?.call(name, was) ?? false)) continue;
    out[name] = was.replacedBy('', at(name));
  }
  return changed ? out : old!;
}

/// Whether what [a] and [b] both have is in the same order in them.
bool sameArrangement(List<String> a, List<String> b) {
  final (x, y) = ({...a}, {...b});
  return _sameList([...a.where(y.contains)], [...b.where(x.contains)]);
}

/// Arrangement [first] with the empty slot it has under its old name (none
/// of [there] now) under the one it was given in [other].
List<String> renamedSlot(
  List<String> first,
  List<String> other,
  Set<String> there,
) {
  bool slot(String n) => n.startsWith('n/');
  final old = [...first.where((n) => slot(n) && !there.contains(n))];
  final now = [
    ...other.where((n) => slot(n) && there.contains(n) && !first.contains(n)),
  ];
  return old.length == 1 && now.length == 1
      ? [for (final n in first) n == old.single ? now.single : n]
      : first;
}

/// [first]'s order, with what only [other] has put after what it follows
/// there; without anything not in [there].
List<String> arranged(
  List<String> first,
  List<String> other,
  Set<String> there,
) {
  final out = [...first.where(there.contains)];
  final has = {...out};
  String? before;
  for (final x in other) {
    if (!there.contains(x)) continue;
    if (has.add(x)) {
      out.insert(before == null ? 0 : out.indexOf(before) + 1, x);
    }
    before = x;
  }
  return [...out, ...there.where(has.add)];
}

/// The latest change [records] tell of (0: none).
int latestOf(Records records) => records.values.fold(0, (m, r) => max(m, r.at));

bool sameRecords(Records a, Records b) =>
    identical(a, b) ||
    a.length == b.length && a.entries.every((e) => e.value.sameAs(b[e.key]));

/// [records] as saved and sent.
Map<String, Object?> recordsToJson(Records records) {
  final counts = <int, int>{};
  for (final r in records.values) {
    counts[r.at] = (counts[r.at] ?? 0) + 1;
  }
  // Most were made at the same moment: that's said once.
  final usual = counts.entries.fold((
    0,
    0,
  ), (m, e) => e.value > m.$2 ? (e.key, e.value) : m);
  return {
    'at': usual.$1,
    'i': {
      for (final MapEntry(key: name, value: r) in records.entries)
        name: r.at == usual.$1 && r.over.isEmpty
            ? r.fp
            : [r.fp, r.at, ...r.over],
    },
    if (records.values.any((r) => r.order != null))
      'o': {for (final e in records.entries) e.key: ?e.value.order},
  };
}

/// [json] as records; null when that's none.
Records? recordsFromJson(Object? json) {
  if (json is! Map || json['i'] is! Map) return null;
  final usual = json['at'] as int? ?? 0;
  final orders = (json['o'] as Map?) ?? const {};
  List<String>? order(Object? name) => (orders[name] as List?)?.cast<String>();
  return {
    for (final MapEntry(key: name, value: r) in (json['i'] as Map).entries)
      '$name': r is List
          ? ItemRecord(
              fp: r[0] as String,
              at: r[1] as int,
              over: [...r.skip(2).cast<String>()],
              order: order(name),
            )
          : ItemRecord(fp: '$r', at: usual, order: order(name)),
  };
}
