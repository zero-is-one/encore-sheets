import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../ensemble/shared/shared_scores.dart';
import '../open_reader.dart';
import '../reader_models.dart';

/// One reader tab: a score (read from a setlist, if [setlistId]) and the
/// page it was left on.
class ReaderTab {
  ReaderTab({
    required this.scoreId,
    this.setlistId,
    this.slot,
    this.page,
    this.blank = false,
  });

  int scoreId;
  String? setlistId;
  int? slot;

  /// 0-based page last shown in this tab (null: where the score was left).
  int? page;

  /// Opened with the tab bar's +, and nothing picked in it yet: it is named
  /// "New tab" and shows the search panel.
  bool blank;

  Score? get score =>
      Library.shared.tryById(scoreId) ??
      // One a leader shared for a session (Ensemble).
      SharedScores.shared.scoreById(scoreId);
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

  /// How far along the tab bar is scrolled: each reader builds its own.
  double barOffset = 0;

  int get active => _active;
  ReaderTab? get current => tabs.isEmpty ? null : tabs[_active];

  /// Whether the tab bar shows.
  bool get barShown => tabs.length > 1 || ReaderPrefs.shared.alwaysShowTabs;

  /// The reader now shows [score] (from [setlist], at [slot], on [page]):
  /// the current tab follows it. Returns that tab.
  /// A [blank] tab stays blank while [keepBlank] (its reader opened on the
  /// search panel); anything opened in it after that fills it.
  ReaderTab showing(
    Score score, {
    Setlist? setlist,
    int? slot,
    int? page,
    bool keepBlank = false,
  }) {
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
    final filled = tab.blank && !keepBlank;
    if (filled) tab.blank = false;
    if (changed || filled) notifyListeners();
    return tab;
  }

  /// What the current tab already shows was picked for it: no longer a
  /// blank one.
  void fill() {
    final tab = current;
    if (tab == null || !tab.blank) return;
    tab.blank = false;
    notifyListeners();
  }

  /// Adds a tab for [score] just after the current one and makes it
  /// current.
  ReaderTab add(
    Score score, {
    Setlist? setlist,
    int? slot,
    int? page,
    bool blank = false,
  }) {
    final tab = ReaderTab(
      scoreId: score.id,
      setlistId: setlist?.id,
      slot: slot,
      page: page,
      blank: blank,
    );
    _active = tabs.isEmpty ? 0 : _active + 1;
    tabs.insert(_active, tab);
    notifyListeners();
    return tab;
  }

  /// The tab [dir] (1 or -1) along from the current one, round the ends;
  /// the current one when it's alone.
  int beside(int dir) => tabs.isEmpty ? _active : (_active + dir) % tabs.length;

  /// Closes the tabs whose score is gone for good (deleted from the
  /// Trash): there is nothing to show in them. The current tab stays.
  void dropDead() {
    final was = current;
    final before = tabs.length;
    tabs.removeWhere((t) => t != was && t.score == null);
    if (was == null || tabs.length == before) return;
    _active = tabs.indexOf(was);
    notifyListeners();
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

  /// Score [id] is gone for good (one shared for a session): closes the
  /// tabs it was left in. The current tab stays, as the reader is on its
  /// way to another score.
  void forget(int id) {
    final was = current;
    final before = tabs.length;
    tabs.removeWhere((t) => t != was && t.scoreId == id);
    if (was == null || tabs.length == before) return;
    _active = tabs.indexOf(was);
    notifyListeners();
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

  /// Forgets every tab (another library was put in place; tests).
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
    // A blank tab opens on the search panel, to pick what goes in it.
    pop: pop ?? (tab.blank ? ReaderPop.search : null),
  );
}

/// Opens [score] (from [setlist] at [slot], on [page]) in a new tab and
/// shows it, with [pop] open; a [blank] one is named "New tab" and opens
/// on the search panel until something is picked in it.
void openInNewTab(
  BuildContext context,
  Score score, {
  Setlist? setlist,
  int? slot,
  int? page,
  ReaderPop? pop,
  bool blank = false,
}) {
  final tab = ReaderTabs.shared.add(
    score,
    setlist: setlist,
    slot: slot,
    page: page,
    blank: blank,
  );
  showTab(context, tab, pop: pop);
}
