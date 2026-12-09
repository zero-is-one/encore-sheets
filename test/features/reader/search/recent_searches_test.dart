import 'package:encore_sheets/features/reader/search/recent_searches.dart';
import 'package:encore_sheets/features/reader/settings/setting_entries.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final recent = RecentSearches.shared;
  setUp(recent.clear);

  test('newest first, once each (any case), blanks ignored', () {
    recent
      ..add('bach')
      ..add('  ')
      ..add('nocturne')
      ..add('Bach ');
    expect(recent.queries, ['Bach', 'nocturne']);
  });

  test('keeps the last ten', () {
    for (var i = 0; i < 12; i++) {
      recent.add('q$i');
    }
    expect(recent.queries, hasLength(RecentSearches.keep));
    expect(recent.queries.first, 'q11');
    expect(recent.queries.last, 'q2');
  });

  test('setlists opened: newest first, once each, the last ten', () {
    for (var i = 0; i < RecentSearches.keepSetlists + 2; i++) {
      recent.openedSetlist('l$i');
    }
    recent.openedSetlist('l5');
    expect(recent.setlistIds, hasLength(RecentSearches.keepSetlists));
    expect(recent.setlistIds.take(2), ['l5', 'l11']);
    recent.clear();
    expect(recent.setlistIds, isEmpty);
  });

  test('remove and clear', () {
    recent
      ..add('a')
      ..add('b')
      ..remove('a');
    expect(recent.queries, ['b']);
    recent.clear();
    expect(recent.queries, isEmpty);
  });

  test('tools and settings join searches, newest first, once each', () {
    recent
      ..add('bach')
      ..used(const RecentPick.tool(ReaderTool.crop))
      ..used(const RecentPick.setting(SettingEntry.theme))
      ..used(const RecentPick.tool(ReaderTool.crop));
    expect(recent.picks, const [
      RecentPick.tool(ReaderTool.crop),
      RecentPick.setting(SettingEntry.theme),
      RecentPick.query('bach'),
    ]);
    expect(recent.queries, ['bach']);
  });

  test('tools and settings are kept apart from the searches kept', () {
    for (var i = 0; i < RecentSearches.keep; i++) {
      recent.add('q$i');
    }
    for (final t in ReaderTool.values.take(RecentSearches.keepUsed + 2)) {
      recent.used(RecentPick.tool(t));
    }
    expect(recent.queries, hasLength(RecentSearches.keep));
    expect(
      recent.picks.where((p) => p.tool != null),
      hasLength(RecentSearches.keepUsed),
    );
  });

  test('picks read back from their keys; unknown ones are dropped', () {
    for (final p in const [
      RecentPick.query('a:b'),
      RecentPick.tool(ReaderTool.sync),
      RecentPick.setting(SettingEntry.zoomOut),
    ]) {
      expect(RecentPick.fromKey(p.key), p);
    }
    expect(RecentPick.fromKey('t:gone'), isNull);
    expect(RecentPick.fromKey('q:'), isNull);
  });
}
