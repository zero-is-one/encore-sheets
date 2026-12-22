import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('picking what a new tab already shows names it', () {
    Library.shared = Library.sample();
    final score = Library.shared.scores.first;
    final tabs = ReaderTabs()..add(score);
    tabs.add(score, blank: true);
    var heard = 0;
    tabs
      ..addListener(() => heard++)
      ..fill();
    expect(tabs.current!.blank, isFalse);
    expect(heard, 1);
    tabs.fill();
    expect(heard, 1);
  });

  final a = sampleScores[0];
  final b = sampleScores[1];
  final c = sampleScores[2];
  late ReaderTabs tabs;

  setUp(() {
    tabs = ReaderTabs();
    ReaderPrefs.shared.alwaysShowTabs = false;
  });

  test('the bar is hidden with one tab, shown with two', () {
    tabs.showing(a, page: 3);
    expect(tabs.tabs, hasLength(1));
    expect(tabs.barShown, isFalse);
    tabs.add(b);
    expect(tabs.barShown, isTrue);
  });

  test('Always show tab bar shows it for a single tab', () {
    tabs.showing(a);
    ReaderPrefs.shared.alwaysShowTabs = true;
    addTearDown(() => ReaderPrefs.shared.alwaysShowTabs = false);
    expect(tabs.barShown, isTrue);
  });

  test('the current tab follows what the reader shows', () {
    tabs.showing(a, page: 4);
    tabs.showing(a);
    expect(tabs.current!.page, 4, reason: 'same score keeps its page');
    tabs.showing(b);
    expect(tabs.current!.scoreId, b.id);
    expect(tabs.current!.page, isNull, reason: 'another score starts afresh');
    expect(tabs.tabs, hasLength(1));
  });

  test('a new tab goes just after the current one and becomes current', () {
    tabs
      ..showing(a)
      ..add(b);
    tabs.select(0);
    final added = tabs.add(c, page: 2);
    expect([for (final t in tabs.tabs) t.scoreId], [a.id, c.id, b.id]);
    expect(tabs.current, same(added));
    expect(tabs.active, 1);
  });

  test('the next and previous tab go round the ends', () {
    expect(tabs.beside(1), 0);
    tabs.showing(a);
    expect(tabs.beside(1), 0, reason: 'alone: stays');
    tabs
      ..add(b)
      ..add(c);
    expect(tabs.active, 2);
    expect(tabs.beside(1), 0);
    expect(tabs.beside(-1), 1);
    tabs.select(0);
    expect(tabs.beside(-1), 2);
  });

  test('closing tabs keeps the right one current, never the last', () {
    tabs
      ..showing(a)
      ..add(b)
      ..add(c);
    expect(tabs.close(0), isFalse, reason: 'not the current tab');
    expect(tabs.current!.scoreId, c.id);
    expect(tabs.close(1), isTrue, reason: 'the current tab');
    expect(tabs.current!.scoreId, b.id);
    expect(tabs.close(0), isFalse, reason: 'the last tab stays');
    expect(tabs.tabs, hasLength(1));
  });

  test('a blank tab stays blank on its search, fills once something opens', () {
    tabs.showing(a);
    final blank = tabs.add(a, blank: true);
    tabs.showing(a, keepBlank: true);
    expect(blank.blank, isTrue);
    tabs.showing(b);
    expect(blank.blank, isFalse);
    expect(blank.scoreId, b.id);
  });

  test('tabs whose score is gone are dropped, the current one kept', () {
    const gone = Score(id: 987654, title: 'Gone', composer: '');
    tabs
      ..showing(gone)
      ..add(a)
      ..add(gone)
      ..add(b)
      ..select(1);
    final was = tabs.current;
    tabs.dropDead();
    expect([for (final t in tabs.tabs) t.scoreId], [a.id, b.id]);
    expect(tabs.current, same(was));
  });
}
