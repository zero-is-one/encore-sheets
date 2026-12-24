import 'facts.dart';

/// Something wrong after a sync.
class Wrong implements Exception {
  Wrong(this.kind, this.what);

  /// What went wrong, the same for every case of one mistake.
  final String kind;
  final String what;

  @override
  String toString() => '$kind: $what';
}

/// One change a user made to one fact: to [value], or gone (null).
class Act {
  Act(this.id, this.fact, this.value, this.knew, this.what);

  final int id;
  final String fact;
  final String? value;

  /// The acts the device had heard of when it was made.
  final Set<int> knew;
  final String what;

  @override
  String toString() => '#$id $what${value == null ? ' (gone)' : ''}';
}

/// Whether facts [a] and [b] of one holder are settled as one, so that
/// changes to both on two devices count as changes to the same.
typedef Together = bool Function(String a, String b);

/// What the users of all devices did, and so what must be there once a
/// device has heard of it.
class Ledger {
  final acts = <Act>[];

  /// The acts on a holder and what's in it.
  final _in = <String, List<Act>>{};

  /// A piece's score → its book's.
  final books = <String, String>{};

  /// Notes what changed from [before] to [after] on a device that [heard] of
  /// some acts, and has it hear of the new ones.
  void note(Facts before, Facts after, Set<int> heard, String what) {
    final knew = {...heard};
    for (final name in {...before.keys, ...after.keys}) {
      final (was, now) = (before[name], after[name]);
      if (was == now || _wentAlong(name, before, after)) continue;
      final a = Act(acts.length, name, now, knew, what);
      acts.add(a);
      (_in[holderOf(name)] ??= []).add(a);
      heard.add(a.id);
      if (name.split('/bookmark/piece ') case [final book, final piece]) {
        books['score/$piece'] = book;
      }
    }
  }

  /// Whether [name] only changed because something it needs is gone: that
  /// says nothing about it.
  static bool _wentAlong(String name, Facts before, Facts after) {
    bool lost(String other) =>
        before.containsKey(other) && !after.containsKey(other);
    final holder = holderOf(name);
    if (name != holder && lost(holder)) return true;
    if (name.startsWith('list/') && name.endsWith('/library')) {
      return after[name] == '' && lost('library/${before[name]}');
    }
    final p = name.split('/');
    if (p.length < 4 || after.containsKey(name)) return false;
    return switch ((p[0], p[2])) {
      ('list', 'entry') => !after.containsKey('score/${p[3]}'),
      ('score', 'in') => lost('library/${p[3]}'),
      ('score', 'value') => before.keys.any(
        (k) => k.endsWith('/${p.skip(2).join('/')}') && k != name && lost(k),
      ),
      ('library', 'value') => lost('$holder/category/${p[3]}'),
      _ => false,
    };
  }

  /// Those of [all] that no other of them knew of.
  static List<Act> _last(Iterable<Act> all) => [
    for (final a in all)
      if (!all.any((b) => b.knew.contains(a.id))) a,
  ];

  static bool _apart(Act a, Act b) =>
      !identical(a.knew, b.knew) &&
      !a.knew.contains(b.id) &&
      !b.knew.contains(a.id);

  static bool _anyApart(List<Act> acts) =>
      acts.any((a) => acts.any((b) => _apart(a, b)));

  /// Throws [Wrong] unless [facts] is what the acts in [heard] together
  /// leave. Where two devices did different things to one fact, either is
  /// right.
  void check(Facts facts, Set<int> heard, {Together? together}) {
    final known = {
      for (final MapEntry(:key, :value) in _in.entries)
        key: [
          for (final a in value)
            if (heard.contains(a.id)) a,
        ],
    };
    for (final MapEntry(key: holder, value: all) in known.entries) {
      if (all.isEmpty) continue;
      final last = _last(all.where((a) => a.fact == holder));
      final gone = last.where((a) => a.value == null);
      // Deleted here while it was changed there: which is later decides.
      final torn = gone.any((g) => all.any((a) => _apart(a, g)));
      if (!facts.containsKey(holder)) {
        if (!torn && gone.isEmpty && !_goesWith(holder, facts)) {
          throw Wrong('LOST ${_kind(holder)}', '$holder: $last');
        }
        continue;
      }
      if (!torn && gone.length == last.length && !_needed(holder, facts)) {
        throw Wrong('BACK ${_kind(holder)}', '$holder: $last');
      }
      // What came back may be as one of the devices had it.
      if (all.any((a) => a.fact == holder && a.value == null) &&
          _anyApart(all)) {
        continue;
      }
      final family = [
        ...all,
        ...?known[books[holder]],
        for (final MapEntry(key: piece, value: book) in books.entries)
          if (book == holder) ...?known[piece],
      ];
      for (final name in {for (final a in all) a.fact}) {
        if (name != holder) _one(name, facts, all, family, together);
      }
    }
  }

  void _one(
    String name,
    Facts facts,
    List<Act> all,
    List<Act> family,
    Together? together,
  ) {
    final now = facts[name];
    final last = _last(all.where((a) => a.fact == name));
    if (last.any((a) => a.value == now)) return;
    if (together != null &&
        _anyApart([
          for (final a in family)
            if (a.fact == name || together(name, a.fact)) a,
        ])) {
      return;
    }
    if ((now ?? '').isEmpty && _goesWith(name, facts)) return;
    final gone = last.every((a) => a.value == null);
    if (name.contains('/stroke/') &&
        (now == onKeptLayer || now != null && gone) &&
        _anyApart([
          for (final a in family)
            if (a.fact.contains('/stroke/') || a.fact.endsWith('/pages')) a,
        ])) {
      // The same page marked on two devices: the other version is kept on
      // a layer of its own, with what was erased in the one that shows.
      return;
    }
    final kind = now == null
        ? 'LOST'
        : gone
        ? 'BACK'
        : 'OTHER';
    throw Wrong(
      '$kind ${_kind(name)}',
      '$name is $now, not ${[for (final a in last) '${a.value} by $a']}',
    );
  }

  /// Whether deleted [holder] stays for something that needs it: a book for
  /// its pieces.
  bool _needed(String holder, Facts facts) =>
      books.entries.any((e) => e.value == holder && facts.containsKey(e.key));

  /// Whether [name] isn't in [facts] because something it needs isn't.
  bool _goesWith(String name, Facts facts) {
    if (books[name] case final book?) return !facts.containsKey(book);
    final p = name.split('/');
    if (p[0] == 'list' && p.elementAtOrNull(2) == 'library') return true;
    if (p.length < 4) return false;
    return switch ((p[0], p[2])) {
      ('list', 'entry') => !facts.containsKey('score/${p[3]}'),
      ('score', 'in') => !facts.containsKey('library/${p[3]}'),
      ('score', 'value') => !facts.keys.any(
        (k) =>
            k.startsWith('library/') && k.endsWith('/${p.skip(2).join('/')}'),
      ),
      ('library', 'value') => !facts.containsKey(
        '${holderOf(name)}/category/${p[3]}',
      ),
      _ => false,
    };
  }

  static String _kind(String name) {
    final p = name.split('/');
    return p.length == 2 ? p[0] : '${p[0]} ${p[2]}';
  }
}

/// Throws [Wrong] when [a] and [b] differ.
void sameFacts(String nameA, Facts a, String nameB, Facts b) {
  for (final k in {...a.keys, ...b.keys}) {
    if (a[k] == b[k]) continue;
    final p = k.split('/');
    throw Wrong(
      'DIFFER ${p[0]} ${p.elementAtOrNull(2) ?? ''}',
      '$k: ${a[k]} on $nameA, ${b[k]} on $nameB',
    );
  }
}
