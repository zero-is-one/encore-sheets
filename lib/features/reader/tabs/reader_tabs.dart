import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../open_reader.dart';
import '../reader_models.dart';

/// One reader tab: a score (read from a setlist, if [setlistId]) and the
/// page it was left on.
class ReaderTab {
  ReaderTab({required this.scoreId, this.setlistId, this.slot, this.page});

  int scoreId;
  String? setlistId;
  int? slot;

  /// 0-based page last shown in this tab (null: where the score was left).
  int? page;

  Score? get score => Library.shared.tryById(scoreId);
  Setlist? get setlist => switch (setlistId) {
    final id? => Library.shared.setlistById(id),
    null => null,
  };
}

/// The reader's tabs, like a web browser's: each holds a score and its
/// page, and the reader shows the [current] one. Opening a score in the
/// reader puts it in the current tab; "New tab" (title dropdown, a list
/// row's menu, the details panel's menu, the tab bar's +) adds another.
/// The tab bar shows once there is more than one, or always if
/// [ReaderPrefs.alwaysShowTabs] is on.
class ReaderTabs extends ChangeNotifier {
  static final shared = ReaderTabs();

  final List<ReaderTab> tabs = [];
  int _active = 0;

  int get active => _active;
  ReaderTab? get current => tabs.isEmpty ? null : tabs[_active];

  /// Whether the tab bar shows.
  bool get barShown => tabs.length > 1 || ReaderPrefs.shared.alwaysShowTabs;

  /// The reader now shows [score] (from [setlist], at [slot], on [page]):
  /// the current tab follows it. Returns that tab.
  ReaderTab showing(Score score, {Setlist? setlist, int? slot, int? page}) {
    final tab = current;
    if (tab == null) {
      final first = ReaderTab(
        scoreId: score.id,
        setlistId: setlist?.id,
        slot: slot,
        page: page,
      );
      tabs.add(first);
      _active = 0;
      notifyListeners();
      return first;
    }
    final changed = tab.scoreId != score.id || tab.setlistId != setlist?.id;
    tab
      ..scoreId = score.id
      ..setlistId = setlist?.id
      ..slot = slot
      ..page = page ?? (changed ? null : tab.page);
    if (changed) notifyListeners();
    return tab;
  }

  /// Adds a tab for [score] just after the current one and makes it
  /// current.
  ReaderTab add(Score score, {Setlist? setlist, int? slot, int? page}) {
    final tab = ReaderTab(
      scoreId: score.id,
      setlistId: setlist?.id,
      slot: slot,
      page: page,
    );
    _active = tabs.isEmpty ? 0 : _active + 1;
    tabs.insert(_active, tab);
    notifyListeners();
    return tab;
  }

  /// Makes tab [index] current.
  void select(int index) {
    if (index < 0 || index >= tabs.length || index == _active) return;
    _active = index;
    notifyListeners();
  }

  /// Closes tab [index] (never the last one). Returns whether the current
  /// tab changed, so the reader must show the new [current].
  bool close(int index) {
    if (tabs.length < 2 || index < 0 || index >= tabs.length) return false;
    final wasCurrent = index == _active;
    tabs.removeAt(index);
    if (index < _active || _active >= tabs.length) _active--;
    _active = _active.clamp(0, tabs.length - 1);
    notifyListeners();
    return wasCurrent;
  }

  /// Moves tab [from] to [to] (indexes before the move).
  void move(int from, int to) {
    if (from == to || from < 0 || from >= tabs.length) return;
    final current = this.current;
    final tab = tabs.removeAt(from);
    tabs.insert(to.clamp(0, tabs.length), tab);
    _active = tabs.indexOf(current!);
    notifyListeners();
  }

  /// [ReaderPrefs.alwaysShowTabs] changed: the bar shows or hides.
  void prefsChanged() => notifyListeners();

  /// Forgets every tab (tests, and leaving the reader for good).
  @visibleForTesting
  void reset() {
    tabs.clear();
    _active = 0;
    notifyListeners();
  }
}

/// Shows [tab] in the reader in place of what is open (no animation, as a
/// browser switches tabs).
void showTab(BuildContext context, ReaderTab tab, {ReaderPop? pop}) {
  final score = tab.score;
  if (score == null) return;
  final setlist = tab.setlist;
  replaceReader(
    context,
    score,
    setlist: setlist,
    setlistSlot: setlist == null ? null : tab.slot,
    page: tab.page,
    controls: true,
    instant: true,
    pop: pop,
  );
}

/// Opens [score] (from [setlist] at [slot], on [page]) in a new tab and
/// shows it, with [pop] open.
void openInNewTab(
  BuildContext context,
  Score score, {
  Setlist? setlist,
  int? slot,
  int? page,
  ReaderPop? pop,
}) {
  final tab = ReaderTabs.shared.add(
    score,
    setlist: setlist,
    slot: slot,
    page: page,
  );
  showTab(context, tab, pop: pop);
}
