import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/links/encore_link.dart';
import 'package:encore_sheets/features/share/share_formats.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

EncoreLink? _parse(String s) => EncoreLink.parse(Uri.parse(s));

void main() {
  setUp(() => Library.shared = Library.sample());

  test('a score with no composer is just its title in a text list', () {
    final lib = Library.shared;
    final s = lib.scores.first;
    lib.update(s.copyWith(title: 'Etude', composer: ''));
    final list = lib.saveSetlist(
      Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: [s.id]),
    );
    expect(scoresAsText(_l10n, list.scores), '1. Etude');
  });

  group('parse', () {
    test('score and setlist links', () {
      expect(_parse('encore://score/12'), const ScoreLink('12'));
      expect(_parse('ENCORE://Score/3/'), const ScoreLink('3'));
      expect(_parse('encore:score/4'), const ScoreLink('4'));
      expect(_parse('encore://setlist/spring'), const SetlistLink('spring'));
    });

    test('scoreLink and setlistLink parse back', () {
      final lib = Library.shared;
      final score = lib.scores.first;
      final setlist = lib.setlists.first;
      expect(_parse(scoreLink(score)), ScoreLink(score.uid));
      expect(_parse(setlistLink(setlist)), SetlistLink(setlist.uid));
    });

    test('a piece of a setlist, and the Setlists list', () {
      const link = SetlistLink('spring', piece: 'a b&c', slot: 2);
      expect(_parse('${link.uri}'), link);
      expect(
        _parse('encore://setlist/spring?slot=x'),
        const SetlistLink('spring'),
      );
      expect(_parse('encore://setlists'), isA<SetlistsLink>());
      expect(_parse('${SetlistsLink.uri}'), isA<SetlistsLink>());
    });

    test('other links are ignored', () {
      expect(_parse('https://score/12'), isNull);
      expect(_parse('encore://ensemble/ABC123'), isNull);

      expect(_parse('encore://score'), isNull);
      expect(_parse('encore://score/1/2'), isNull);
    });
  });

  group('resolve', () {
    test('a score opens on its own', () {
      final score = Library.shared.scores.first;
      final t = resolveLink(ScoreLink(score.uid), Library.shared);
      expect(t.score, same(score));
      expect(t.setlist, isNull);
      expect(t.missing, isNull);
    });

    test('an older link by library id still opens the score', () {
      final score = Library.shared.scores.first;
      final t = resolveLink(ScoreLink('${score.id}'), Library.shared);
      expect(t.score, same(score));
    });

    test('an unknown or trashed score is missing', () {
      final t = resolveLink(const ScoreLink('9999'), Library.shared);
      expect(t.score, isNull);
      expect(t.missing, LinkMissing.score);
      expect(t.missing!.message(_l10n), 'That score isn\'t in this library');
      final lib = Library.shared..trashScores([3]);
      expect(resolveLink(const ScoreLink('3'), lib).missing, isNotNull);
    });

    test('the playing setlist resumes at its current piece', () {
      final lib = Library.shared;
      final active = lib.activeSetlist!;
      final t = resolveLink(SetlistLink(active.id), lib);
      expect(t.setlist, same(active));
      expect(t.score, active.scores[active.position - 1]);
    });

    test('another setlist starts at its first piece', () {
      final lib = Library.shared;
      final other = lib.setlists.firstWhere(
        (l) => !l.active && l.scores.isNotEmpty,
      );
      final t = resolveLink(SetlistLink(other.id), lib);
      expect(t.score, other.scores.first);
    });

    test('a piece link finds its piece where it is now', () {
      final lib = Library.shared;
      final l = lib.saveSetlist(
        const Setlist(
          id: 'new',
          name: 'Wedding',
          meta: '',
          scoreIds: [3, 1, 2, 1],
        ),
      );
      (int, int?) at(int score, int slot) {
        final t = resolveLink(
          SetlistLink(l.uid, piece: lib.byId(score).uid, slot: slot),
          lib,
        );
        expect(t.setlist!.id, l.id);
        return (t.score!.id, t.slot);
      }

      expect(at(1, 1), (1, 1));
      expect(at(1, 3), (1, 3));
      // Moved since: the nearest one.
      expect(at(3, 2), (3, 0));
      // Taken out since: what's in its place, or the last piece.
      expect(at(4, 2), (2, 2));
      expect(at(4, 9), (1, 3));
    });

    test('an unknown setlist is missing', () {
      final t = resolveLink(const SetlistLink('nope'), Library.shared);
      expect(t.score, isNull);
      expect(t.missing, LinkMissing.setlist);
      expect(t.missing!.message(_l10n), 'That setlist isn\'t in this library');
    });
  });
}
