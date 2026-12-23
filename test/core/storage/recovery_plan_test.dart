import 'package:encore_sheets/core/storage/recovery_plan.dart';
import 'package:flutter_test/flutter_test.dart';

KnownScore _score(int id, String uid, {String? added, String? file}) => (
  id: id,
  uid: uid,
  title: uid,
  composer: '',
  pages: 1,
  added: added,
  file: file ?? 'scores/$id.pdf',
);

RecoveryPlan _plan(
  Map<String, KnownScore?> here,
  List<KnownScore> copy, {
  Set<String> incoming = const {},
  Set<String> same = const {},
  int used = 0,
}) => RecoveryPlan(
  here: here,
  copy: copy,
  incoming: incoming,
  same: same,
  used: used,
  nameFor: (id) => 'Recovered $id',
);

void main() {
  test('PDFs of scores the copy has stay with them', () {
    final p = _plan(
      {
        'scores/1.pdf': _score(1, 'a'),
        'scores/2.pdf': null,
        'scores/3.pdf': _score(3, 'c'),
      },
      [_score(1, 'a'), _score(2, 'b')],
    );
    expect(p.out, isEmpty);
    expect(p.moved, isEmpty);
    expect([for (final s in p.pdfs) (s.id, s.title)], [(3, 'c')]);
  });

  test('a uid changed by sync since is still the same score', () {
    final p = _plan(
      {'scores/1.pdf': _score(1, 'new', added: '2026-01-02')},
      [_score(1, 'old', added: '2026-01-02')],
    );
    expect(p.out, isEmpty);
    expect(p.pdfs, isEmpty);
  });

  test('the ids of another library get their own PDFs back', () {
    final p = _plan(
      {'scores/1.pdf': _score(1, 'y1'), 'scores/2.pdf': null},
      [_score(1, 'x1'), _score(2, 'x2')],
      used: 7,
    );
    expect(p.moved, {
      'scores/1.pdf': 'scores/8.pdf',
      'scores/2.pdf': 'scores/9.pdf',
    });
    expect([for (final s in p.pdfs) s.title], ['y1', 'Recovered 9']);
  });

  test('a score with another id in the copy keeps its PDF', () {
    // As another device has it, with the same library by sync.
    final p = _plan(
      {'scores/1.pdf': _score(1, 'a'), 'scores/2.pdf': _score(2, 'b')},
      [_score(1, 'b'), _score(2, 'a')],
    );
    expect(p.moved, {
      'scores/1.pdf': 'scores/2.pdf',
      'scores/2.pdf': 'scores/1.pdf',
    });
    expect(p.pdfs, isEmpty);
  });

  test('the copy brings its own PDFs', () {
    final p = _plan(
      {
        'scores/1.pdf': _score(1, 'a'),
        'scores/2.pdf': _score(2, 'y'),
        'scores/3.pdf': _score(3, 'c'),
      },
      [_score(1, 'a'), _score(2, 'b'), _score(3, 'c')],
      incoming: {'scores/1.pdf', 'scores/2.pdf', 'scores/9.pdf'},
      same: {'scores/3.pdf'},
    );
    expect(p.out, ['scores/1.pdf', 'scores/2.pdf']);
    expect(p.moved, {'scores/2.pdf': 'scores/10.pdf'});
    expect([for (final s in p.pdfs) s.path], ['scores/10.pdf', 'scores/9.pdf']);
  });

  test('a PDF a restore gave another name is told by it', () {
    final p = _plan({
      'scores/5-x1.pdf': _score(5, 'e', file: 'scores/5-x1.pdf'),
    }, const []);
    expect(p.pdfs.single.id, 5);
    expect(p.pdfs.single.path, 'scores/5-x1.pdf');
  });
}
