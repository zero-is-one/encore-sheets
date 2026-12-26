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
      if (name.endsWith('/$linkOrder')) continue;
      final (was, now) = (before[name], after[name]);
      if (was == now || _wentAlong(name, before, after, what)) continue;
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
  static bool _wentAlong(String name, Facts before, Facts after, String what) {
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
      ('list', 'entry') =>
        !after.containsKey('score/${p[3]}') && !what.startsWith('take '),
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
  void check(Facts facts, Set<int> heard) {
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
        if (_wentWithBook(holder, last, known, facts)) {
          throw Wrong('LOST ${_kind(holder)} of a book', '$holder: $last');
        }
        if (!torn &&
            gone.isEmpty &&
            !_goesWith(holder, facts) &&
            // Deleted with its book, it stays in the Trash when that's
            // recovered on a device that never had the piece.
            !(known[books[holder]] ?? const []).any(
              (a) => a.fact == books[holder] && a.value == null,
            ) &&
            !_lostPages(holder, known, facts)) {
          throw Wrong('LOST ${_kind(holder)}', '$holder: $last');
        }
        continue;
      }
      if (!torn &&
          gone.length == last.length &&
          !_needed(holder, facts) &&
          !_wasNeeded(holder, gone, known) &&
          !_deletedWithBook(holder, gone, known) &&
          !_pagesBack(gone, known[books[holder]])) {
        throw Wrong('BACK ${_kind(holder)}', '$holder: $last');
      }
      // What came back may be as one of the devices had it.
      if (all.any((a) => a.fact == holder && a.value == null) &&
          (_anyApart(all) ||
              _deletedWithBook(holder, gone, known) ||
              _pagesBack(gone, known[books[holder]]))) {
        continue;
      }
      final family = [
        ...all,
        ...?known[books[holder]],
        for (final MapEntry(key: piece, value: book) in books.entries)
          if (book == holder) ...?known[piece],
      ];
      for (final name in {for (final a in all) a.fact}) {
        if (name != holder) _one(name, facts, all, family, heard);
      }
    }
  }

  /// Whether [gone] deleted piece [holder] along with its book: it comes back
  /// with that.
  bool _deletedWithBook(
    String holder,
    Iterable<Act> gone,
    Map<String, List<Act>> known,
  ) {
    final book = books[holder];
    return book != null &&
        gone.isNotEmpty &&
        gone.every(
          (g) => (known[book] ?? const []).any(
            (a) =>
                a.fact == book && a.value == null && identical(a.knew, g.knew),
          ),
        );
  }

  /// Whether piece [holder] is only gone because its book was deleted, on
  /// a device that hadn't heard of what brought the book back.
  bool _wentWithBook(
    String holder,
    List<Act> last,
    Map<String, List<Act>> known,
    Facts facts,
  ) {
    final book = books[holder];
    if (book == null || !facts.containsKey(book)) return false;
    final ofBook = known[book] ?? const [];
    final deletions = _last(ofBook.where((a) => a.fact == book));
    // Recovered, on a device that may never have had the piece.
    if (deletions.any((a) => a.value != null)) return false;
    final made = known[holder]!.firstWhere((a) => a.fact == holder);
    return last.every((a) => a.value == null) &&
        _deletedWithBook(holder, last, known) &&
        // Who had both changed the book meanwhile, and nobody the piece's
        // pages.
        ofBook.any(
          (a) =>
              a.knew.contains(made.id) && deletions.every((d) => _apart(a, d)),
        ) &&
        !_lostPages(holder, known, facts);
  }

  void _one(
    String name,
    Facts facts,
    List<Act> all,
    List<Act> family,
    Set<int> heard,
  ) {
    final now = facts[name];
    final last = _last(all.where((a) => a.fact == name));
    if (last.any((a) => a.value == now)) return;
    // Recovered, a score is as it was last, not as the device had it that
    // recovered it.
    if (now != null &&
        all.any((a) => a.fact == holderOf(name) && a.value == null) &&
        all.any((a) => a.fact == name && a.value == now)) {
      return;
    }
    // One over pages that were put in another order meanwhile starts on
    // another one.
    if (name.contains('/bookmark/') &&
        now != null &&
        _anyApart([
          for (final a in family)
            if (a.fact == name || a.fact.endsWith('/pages')) a,
        ])) {
      return;
    }
    final gone = last.every((a) => a.value == null);
    // Deleted with a page that's back, as another device's pages won.
    if (gone && _pagesBack(last, family)) {
      if (now != null) return;
      if (_leftBehind(name, last, all, family, facts)) {
        throw Wrong('LEFT ${_kind(name)}', '$name is on a page that is back');
      }
    }
    if (now == null && _droppedAlong(name, last, heard)) return;
    if ((now ?? '').isEmpty && _goesWith(name, facts)) return;
    if (now == null && last.any((a) => _onLostPage(a, facts))) return;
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
    if (gone && _cameAlong(name, facts, all, last)) return;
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

  /// What of [family] changed the pages of a book, when [act] was made.
  static Act? _pagesOfAct(Act act, Iterable<Act> family) => family
      .where((p) => p.fact.endsWith('/pages') && identical(p.knew, act.knew))
      .firstOrNull;

  /// Whether each of [gone] went as pages of its book were changed, and
  /// another device, not knowing, changed them too.
  static bool _pagesBack(Iterable<Act> gone, List<Act>? family) =>
      gone.isNotEmpty &&
      gone.every((g) {
        final pages = _pagesOfAct(g, family ?? const []);
        return pages != null &&
            family!.any((q) => q.fact == pages.fact && _apart(pages, q));
      });

  /// Whether [name], deleted by [gone] with the page it was on, isn't there
  /// though that page is, by an edit of the pages on a device that had it.
  bool _leftBehind(
    String name,
    List<Act> gone,
    List<Act> all,
    List<Act> family,
    Facts facts,
  ) {
    final now = _pagesOf(holderOf(name), facts);
    return gone.every((g) {
      final had = _last(
        all.where((a) => a.fact == name && g.knew.contains(a.id)),
      );
      if (had.length != 1 || had.single.value == null) return false;
      final split = name.contains('/split/');
      final page = split ? name.split('/')[3] : had.single.value!;
      final pages = _pagesOfAct(g, family)!;
      return int.tryParse(page) != null &&
          !pages.value!.split(',').contains(page) &&
          now.contains(page) &&
          family.any(
            (q) =>
                q.fact == pages.fact &&
                q.value == now.join(',') &&
                _apart(q, pages) &&
                q.knew.contains(had.single.id),
          );
    });
  }

  /// Whether [name], deleted by [gone], is back as part of what another
  /// device changed meanwhile: a piece's bookmark, or a category that got
  /// another value.
  static bool _cameAlong(
    String name,
    Facts facts,
    List<Act> all,
    List<Act> gone,
  ) {
    final p = name.split('/');
    if (name.split('/bookmark/piece ') case [_, final piece]) {
      return facts.containsKey('score/$piece');
    }
    if (p[0] != 'library' || p.length < 4) return false;
    final category = '${holderOf(name)}/category/${p[3]}';
    return switch (p[2]) {
      'category' => all.any(
        (a) =>
            a.value != null &&
            a.fact.startsWith('${holderOf(name)}/value/${p[3]}/') &&
            gone.any((g) => _apart(a, g)),
      ),
      // It was dropped, and then its category, which comes back.
      'value' =>
        facts.containsKey(category) &&
            all.any(
              (a) =>
                  a.fact == category &&
                  a.value == null &&
                  gone.any((g) => a.knew.contains(g.id)),
            ),
      _ => false,
    };
  }

  /// Whether value [name], of a library or a score, went when its category
  /// was dropped, not by somebody it was put there after: that one may be
  /// back for another value.
  bool _droppedAlong(String name, List<Act> last, Set<int> heard) {
    final p = name.split('/');
    if (p.elementAtOrNull(2) != 'value') return false;
    final category = '/category/${p[3]}';
    return last.every(
      (a) => acts.any(
        (g) =>
            g.fact.endsWith(category) &&
            g.value == null &&
            heard.contains(g.id) &&
            !a.knew.contains(g.id),
      ),
    );
  }

  /// The music on the pages of [score], or the book it's from.
  List<String> _pagesOf(String score, Facts facts) =>
      (facts['${books[score] ?? score}/pages'] ?? '').split(',');

  /// Whether what [a] put on a page went with that page.
  bool _onLostPage(Act a, Facts facts) {
    final p = a.fact.split('/');
    final page = switch (p.elementAtOrNull(2)) {
      'bookmark' || 'note' || 'link' || 'stroke' => a.value,
      'split' => p[3],
      _ => null,
    };
    return page != null &&
        int.tryParse(page) != null &&
        !_pagesOf(holderOf(a.fact), facts).contains(page);
  }

  /// Whether piece [score] went with its pages.
  bool _lostPages(String score, Map<String, List<Act>> known, Facts facts) {
    final mark = '${books[score]}/bookmark/piece ${score.split('/').last}';
    return (known[books[score]] ?? const []).any(
      (a) => a.fact == mark && _onLostPage(a, facts),
    );
  }

  /// Whether deleted [holder] stays for something that needs it: a book for
  /// its pieces.
  bool _needed(String holder, Facts facts) =>
      books.entries.any((e) => e.value == holder && facts.containsKey(e.key));

  /// Whether book [holder], deleted by [gone], came back for a piece of it
  /// somebody changed meanwhile: it stays when that piece is deleted later.
  bool _wasNeeded(
    String holder,
    Iterable<Act> gone,
    Map<String, List<Act>> known,
  ) => books.entries.any(
    (e) =>
        e.value == holder &&
        (known[e.key] ?? const []).any((a) => gone.any((g) => _apart(a, g))),
  );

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
    // The place of a score that's gone shows nowhere.
    if (p.elementAtOrNull(2) == 'entry' &&
        ![a, b].any((f) => f.containsKey('score/${p[3]}'))) {
      continue;
    }
    throw Wrong(
      'DIFFER ${p[0]} ${p.elementAtOrNull(2) ?? ''}',
      '$k: ${a[k]} on $nameA, ${b[k]} on $nameB',
    );
  }
}
