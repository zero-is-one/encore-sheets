import 'dart:math';

import 'package:encore_sheets/core/library/file_hash.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/page_ids.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_note.dart';
import 'package:encore_sheets/core/models/setlist_rearrange.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/replace_file.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/bookmark_items.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/practice_cues.dart';
import 'package:encore_sheets/features/trash/earlier_version_actions.dart';
import 'package:flutter/painting.dart';

import 'acts_sorting.dart';
import 'world.dart';

/// Something a user does; what exactly goes by [a], [b] and [c].
typedef Step = ({String what, int device, int a, int b, int c});

/// What users do, and how often.
const actWeights = {
  'import': 3,
  'field': 7,
  'draw': 9,
  'erase': 5,
  'bookmark': 7,
  'unbookmark': 4,
  'note': 3,
  'split': 2,
  'link': 4,
  'pages': 5,
  'delete': 4,
  'recover': 4,
  'purge': 2,
  'setlist': 3,
  'song': 8,
  'edit list': 3,
  'delete list': 2,
  'recover list': 3,
  ...sortingWeights,
};

extension Acts on World {
  /// Does [s] on its device; false when there's nothing to do it to.
  Future<bool> act(Step s) async {
    await on(s.device);
    final what = await _did(s.what, s.a, s.b, s.c);
    if (what == null) return false;
    await note(what);
    return true;
  }

  int _page(Score s, int n) => n % max(1, s.pages);

  Future<String?> _did(String what, int a, int b, int c) async {
    switch (what) {
      case 'import':
        final n = next();
        final pages = [for (var i = 0; i < 2 + b % 3; i++) next()];
        final id = lib.reserveScoreId();
        await replaceFile(AppStorage.file('scores/$id.pdf'), pdfOf(pages));
        lib.add(
          Score(
            id: id,
            title: 'Score $n',
            pages: pages.length,
            addedAt: DateTime.now(),
            file: 'scores/$id.pdf',
          ),
        );
        return 'import Score $n with $pages';
      case 'field':
        final x = score(a);
        if (x == null) return null;
        final n = next();
        final to = switch (b % 5) {
          0 => x.copyWith(composer: 'Composer $n'),
          1 => x.copyWith(rating: x.rating % 5 + 1),
          2 => x.copyWith(era: 'Era $n'),
          3 => x.copyWith(seconds: 60 + n),
          _ => x.copyWith(title: 'Score $n'),
        };
        lib.update(to);
        if (to.title != x.title) renameItemBookmark(to, to.title);
        return 'field ${b % 5} of ${x.title} to $n';
      case 'draw' || 'erase':
        return what == 'draw' ? _draw(a, b) : _erase(a, b, c);
      case 'bookmark':
        final x = score(a);
        if (x == null) return null;
        final (n, start) = (next(), _page(x, b));
        final piece = !x.isItem && c % 3 == 0;
        final end = piece ? min(start + c % 2, x.pages - 1) : start;
        ScoreMarks.of(x.id)
          ..bookmarks.add(
            Bookmark(
              title: 'Mark $n',
              start: start,
              end: end == start ? null : end,
              color: const Color(0xFF00FF00),
              ownItem: piece,
            ),
          )
          ..changed();
        return '${piece ? 'piece' : 'bookmark'} Mark $n on $start–$end '
            'of ${x.title}';
      case 'unbookmark':
        final x = score(a, (s) => ScoreMarks.of(s.id).bookmarks.isNotEmpty);
        if (x == null) return null;
        final marks = ScoreMarks.of(x.id);
        final gone = marks.bookmarks.removeAt(b % marks.bookmarks.length);
        marks.changed();
        return 'unbookmark ${gone.title} of ${x.title}';
      case 'note':
        final x = score(a);
        if (x == null) return null;
        final marks = ScoreMarks.of(x.id);
        if (marks.notes.isNotEmpty && c % 3 == 0) {
          final gone = marks.notes.removeAt(b % marks.notes.length);
          marks.notesChanged();
          return 'drop ${gone.text} of ${x.title}';
        }
        final n = next();
        marks
          ..notes.insert(0, PracticeNote(text: 'note $n', page: _page(x, b)))
          ..notesChanged();
        return 'note $n on page ${_page(x, b)} of ${x.title}';
      case 'split':
        final x = score(a);
        if (x == null) return null;
        final n = next();
        ScoreMarks.of(x.id)
          ..splits[_page(x, b)] = .2 + (n % 60) / 100
          ..changed();
        return 'split of page ${_page(x, b)} of ${x.title}';
      case 'link':
        return _link(score(a), b, c);
      case 'pages':
        return _pages(a, b, c);
      case 'delete':
        final x = score(a);
        if (x == null) return null;
        lib.trashScores([x.id]);
        return 'delete ${x.title}${x.isItem ? ' (a piece)' : ''}';
      case 'recover' || 'purge':
        final x = pick([for (final t in lib.trash) t.score], a);
        if (x == null) return null;
        what == 'recover' ? lib.recover(x.id) : lib.eraseFromTrash(x.id);
        return '$what ${x.title}';
      case 'setlist':
        final n = next();
        lib.saveSetlist(
          Setlist(
            id: 'new',
            name: 'List $n',
            meta: '',
            notes: 'notes $n',
            folder: c.isEven ? 'Folder ${c % 3}' : '',
            scoreIds: [?score(a)?.id],
            placeholders: b.isEven ? [(index: 0, note: 'slot $n')] : const [],
          ),
        );
        return 'setlist List $n';
      case 'song':
        return _song(a, b, c);
      case 'edit list':
        final l = list(a);
        if (l == null) return null;
        final n = next();
        lib.saveSetlist(switch (b % 5) {
          0 => l.copyWith(name: 'List $n'),
          1 => l.copyWith(notes: 'notes $n'),
          2 => l.copyWith(folder: 'Folder ${c % 3}'),
          // About a piece, or all of it.
          3 => l.copyWith(
            stickies: [
              ...l.stickies,
              SetlistNote(
                id: n,
                text: 'note $n',
                place: l.placeAt(c % (l.scoreIds.length + 1)),
              ),
            ],
          ),
          _ => l.copyWith(stickies: [...l.stickies.skip(1)]),
        });
        return 'edit ${b % 5} of ${l.name} to $n';
      case 'delete list':
        final l = list(a);
        if (l == null) return null;
        lib.deleteSetlist(l.id);
        return 'delete ${l.name}';
      case 'recover list':
        final l = pick([for (final t in lib.trashedSetlists) t.setlist], a);
        if (l == null) return null;
        lib.recoverSetlist(l.id);
        return 'recover ${l.name}';
      default:
        return sorting(what, a, b, c);
    }
  }

  /// A new link, one dropped or changed, or the last put first.
  String? _link(Score? x, int b, int c) {
    if (x == null) return null;
    final marks = ScoreMarks.of(x.id);
    final links = marks.links;
    final at = links.isEmpty ? -1 : b % links.length;
    final n = next();
    final what = at < 0 ? 0 : c % 5;
    switch (what) {
      case 2:
        links.removeAt(at);
      case 3:
        links[at].label = 'link $n';
      case 4:
        links.insert(0, links.removeLast());
      default:
        final page = _page(x, b);
        links.add(
          JumpLink(
            label: 'link $n',
            from: page,
            at: const Offset(.5, .5),
            to: page,
          ),
        );
    }
    marks.changed();
    return 'link $n, $what at $at of ${x.title}';
  }

  String? _draw(int a, int b) {
    final x = score(a);
    if (x == null) return null;
    final n = next();
    ScoreInk.of(x.id).add(
      _page(x, b),
      InkItem(
        kind: InkKind.pen,
        layer: 0,
        color: const Color(0xFF111111),
        width: 2,
        points: [
          Offset((n % 100) / 100, (n ~/ 100) / 100),
          const Offset(.5, .5),
        ],
      ),
    );
    return 'draw $n on page ${_page(x, b)} of ${x.title}';
  }

  String? _erase(int a, int b, int c) {
    final x = score(a, (s) => s.annotated);
    if (x == null) return null;
    final ink = ScoreInk.of(x.id);
    final p = pick([
      for (final e in ink.pages.entries)
        if (e.value.isNotEmpty) e.key,
    ], b);
    if (p == null) return null;
    ink.setPage(p, [...ink.on(p)]..removeAt(c % ink.on(p).length));
    return 'erase from page $p of ${x.title}';
  }

  String? _song(int a, int b, int c) {
    final (l, x) = (list(a), score(c));
    if (l == null) return null;
    switch (b % 4) {
      case 0 || 1:
        if (x == null || l.scoreIds.contains(x.id)) return null;
        lib.addToSetlist(l.id, [x.id]);
        return 'add ${x.title} to ${l.name}';
      case 2:
        final id = pick(l.scoreIds, c);
        if (id == null) return null;
        lib.removeFromSetlist(l.id, id);
        return 'take ${lib.tryById(id)?.title} out of ${l.name}';
      default:
        if (l.scoreIds.length < 2) return null;
        lib.saveSetlist(
          l.rearranged([for (var i = l.scoreIds.length - 1; i >= 0; i--) i]),
        );
        return 'turn ${l.name} around';
    }
  }

  /// Moves, deletes or inserts a page, as the page editor does.
  Future<String?> _pages(int a, int b, int c) async {
    final x = score(a, (s) => !s.isItem);
    if (x == null) return null;
    adoptStrayPieces(x);
    final was = musicOf(x, await look());
    final order = <int?>[for (var i = 0; i < was.length; i++) i];
    if (b % 3 == 0 && order.length > 1) {
      order.removeAt(c % order.length);
    } else if (b % 3 == 1) {
      order.insert(c % (order.length + 1), null);
    } else {
      final page = order.removeAt(b % order.length);
      order.insert(c % (order.length + 1), page);
    }
    final pages = [for (final o in order) o == null ? next() : was[o]];
    await keepEarlierVersion(x);
    final before = (await PageIds.now(x))!;
    final bytes = pdfOf(pages);
    await replaceFile(AppStorage.file(x.file!), bytes);
    final fresh = PageIds.of(hashBytes(bytes), pages.length);
    PageIds.save(x.id, PageIds.moved(before, order, fresh));
    Library.bumpRevision(x.id);
    lib.update(
      lib.byId(x.id).copyWith(pages: pages.length).stamped([
        ScoreSection.document,
      ], DateTime.now()),
    );
    ScoreInk.of(x.id).remapPages(order);
    ScoreMarks.of(x.id).remapPages(order, had: was.length);
    PracticeCues.remapPages(x.id, order);
    return 'pages of ${x.title}: $order';
  }
}
