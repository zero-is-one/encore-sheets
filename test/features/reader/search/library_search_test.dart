import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/search/library_search.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/setting_entries.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _en = lookupAppLocalizations(const Locale('en'));

LibrarySearch _search(String q, {List<String> recent = const []}) =>
    searchLibrary(q, recent: recent, l10n: _en);

void main() {
  setUp(() => Library.shared = Library.sample());

  test('no query: past searches, recent scores, playing setlist first, '
      'every tool and setting, no best match', () {
    final found = _search('  ', recent: ['bach', 'nocturne']);
    expect(found.recent, ['bach', 'nocturne']);
    expect(
      found.scores.map((s) => s.id),
      Library.shared.scores.take(recentScoreCount).map((s) => s.id),
    );
    expect(found.setlists, hasLength(Library.shared.setlists.length));
    expect(found.setlists.first.active, isTrue);
    expect(found.tools, ReaderTool.values);
    expect(found.settings, SettingEntry.values);
    expect(found.best, isNull);
  });

  test('no query: the setlist played, then those opened lately, first', () {
    final setlists = Library.shared.visibleSetlists;
    final active = setlists.firstWhere((l) => l.active);
    final others = [
      for (final l in setlists)
        if (!l.active) l.id,
    ];
    final found = searchLibrary(
      '',
      recent: const [],
      l10n: _en,
      openedSetlists: [others[1], active.id, others[0], 'deleted'],
    );
    expect(found.setlists.take(3).map((l) => l.id), [
      active.id,
      others[1],
      others[0],
    ]);
    expect(found.recentSetlists, 3);
    // The rest follow, each once.
    expect(found.setlists, hasLength(setlists.length));
    expect(found.setlists.toSet(), hasLength(setlists.length));
  });

  test('a query narrows scores, setlists and past searches', () {
    final found = _search(
      'Minuet',
      recent: ['minuet', 'bach minuet', 'nocturne'],
    );
    expect(found.scores.map((s) => s.title), contains('Minuet in G Major'));
    expect(
      found.scores.every((s) => s.title.toLowerCase().contains('minuet')),
      isTrue,
    );
    // The search typed in full isn't suggested back.
    expect(found.recent, ['bach minuet']);
    expect(found.setlists, isEmpty);
  });

  test('cached score text follows changes to search fields', () {
    final fields = GeneralSettings.shared.searchIn;
    final original = fields.toSet();
    addTearDown(
      () => fields
        ..clear()
        ..addAll(original),
    );
    fields
      ..clear()
      ..add(SearchField.title);
    expect(_search('elise').scores, isNotEmpty);
    fields
      ..clear()
      ..add(SearchField.composer);
    expect(_search('elise').scores, isEmpty);
  });

  test('setlists match by name', () {
    expect(_search('spring').setlists.map((l) => l.id), ['spring']);
  });

  test('tools and settings match by name', () {
    final found = _search('theme');
    expect(found.settings, [SettingEntry.theme]);
    expect(_search('crop').tools, [ReaderTool.crop]);
  });

  test('a setting matches its category, after those named for it', () {
    final found = _search('display');
    // The Display tool and the Display category's settings.
    expect(found.tools, [ReaderTool.display]);
    expect(found.settings, contains(SettingEntry.theme));
    expect(found.settings, contains(SettingEntry.zoomOut));
  });

  test('best match: starts-with beats holds, across kinds', () {
    // "Page turners" starts with "page"; no score title does.
    expect(_search('page turn').best?.setting, SettingEntry.pageTurners);
    // Only a score is named for it.
    expect(_search('clair').best?.score?.title, 'Clair de Lune');
    // The Display tool starts with it; the Display settings only sit in
    // a category named for it.
    expect(_search('display').best?.tool, ReaderTool.display);
  });

  test('best first within a kind, ties in their own order', () {
    expect(matchRank('Page transitions', 'page'), 3);
    expect(matchRank('Flip scores', 'scores'), 2);
    expect(matchRank('Gestures', 'stur'), 1);
    expect(matchRank('Gestures', 'x'), 0);
    final settings = _search('page').settings;
    expect(settings.first, SettingEntry.pageTurners);
    expect(settings.indexOf(SettingEntry.transitions), 1);
    expect(
      settings.indexOf(SettingEntry.pageAlign),
      greaterThan(settings.indexOf(SettingEntry.transitions)),
    );
  });

  test('a search finds its words in any order', () {
    Library.shared = Library.sample();
    Library.shared.add(
      const Score(id: 910, title: 'Prelude in C', composer: 'J. S. Bach'),
    );
    final found = searchLibrary(
      'bach  prelude',
      recent: const [],
      l10n: lookupAppLocalizations(const Locale('en')),
    );
    expect(found.scores.map((s) => s.id), contains(910));
  });
}
