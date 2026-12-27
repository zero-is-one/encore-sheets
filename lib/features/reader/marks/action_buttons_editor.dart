import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../practice/metronome.dart';
import 'mark_choice.dart';
import 'mark_drag.dart';
import 'score_marks.dart';
import 'score_marks_json.dart';

export 'mark_choice.dart';

/// What hangs under the Buttons editor's bar: nothing, everything in the
/// score, or the pedal and how jumps look.
enum EditorDrawer { none, list, pedal }

/// Where a jump that lands at the start of the score lands: the top
/// corner of the first page.
const scoreStartLanding = Offset(0.06, 0.05);

/// What a tap on the page does while a jump is being placed.
enum Placing {
  nothing,

  /// A jump's start (one being placed again).
  linkStart,

  /// Where a jump lands: a new one, one placed again, or one re-aimed.
  linkLanding,
}

/// The Buttons editor's state (Tools › Buttons). Editing makes the page a
/// target: a tap on an empty spot opens a menu there ([spot]) asking what
/// a tap should do; a jump then asks where it lands ([placing]). A tap on
/// a mark selects it and opens its card. Undo covers everything changed
/// since it opened. Jumps ([JumpLink]) and buttons ([PageButton]) live in
/// [marks]; to the user both are buttons.
class ActionButtonsEditor extends ChangeNotifier {
  ActionButtonsEditor(this.marks, {this.metronome})
    : _opened = _snapshot(marks),
      _pages = marks.pageChanges;

  final ScoreMarks marks;

  /// The score's metronome: a tempo button's number is in its beat.
  final Metronome? metronome;
  final int _pages;

  /// The pages changed since it opened: what Undo has is for the old ones,
  /// and another editor takes over.
  bool get outdated => marks.pageChanges != _pages;
  final Map<String, Object?> _opened;
  final List<Map<String, Object?>> _undo = [];

  /// The mark being dragged, and the pages it can go on.
  final drag = MarkDrag();

  EditorDrawer drawer = EditorDrawer.none;
  Placing placing = Placing.nothing;

  /// A new jump's name, from its kind.
  String linkName = '';

  /// The new jump lands at the start of the score (D.C.): its start is
  /// the only tap.
  bool landsAtStart = false;

  /// A new (or re-placed) jump's start, once known.
  ({int page, Offset at})? linkStart;

  /// The page offered for the landing while [Placing.linkLanding]: the
  /// start's page at first, then the one picked in the page strip.
  int landingPage = 0;

  /// The jump being placed again or re-aimed (null: a new one).
  JumpLink? target;

  JumpLink? selectedLink;
  PageButton? selectedButton;

  /// The selected button's card opened to write its note: the field takes
  /// the keyboard.
  bool writing = false;

  /// An empty spot tapped on page `page` at `at` (page fractions): the
  /// menu there asks what a tap should do.
  ({int page, Offset at})? spot;

  /// Where a finger or click last went down on a page, on screen.
  Offset? pointer;

  /// Where the open menu or card sits beside, on screen (the tap that
  /// opened it); null: under the bar.
  Offset? anchor;

  /// The button being turned into a jump, until the landing is chosen. It
  /// stays among the marks (not shown) until then, so leaving halfway loses
  /// nothing.
  PageButton? get converting => _converting;
  PageButton? _converting;

  bool get canUndo => _undo.isNotEmpty;

  /// Something changed since the editor opened.
  bool get edited => canUndo;

  /// A jump or button is selected: its card shows.
  bool get hasSelection => selectedLink != null || selectedButton != null;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void _deselect() {
    selectedLink = null;
    selectedButton = null;
    writing = false;
  }

  /// Opens drawer [d] under the bar, or shuts it if it's open.
  void toggleDrawer(EditorDrawer d) => update(() {
    drawer = drawer == d ? EditorDrawer.none : d;
    cancelPlacing();
    spot = null;
    _deselect();
  });

  /// Shuts the spot menu, the selected mark's card and any drawer.
  void close() => update(() {
    spot = null;
    drawer = EditorDrawer.none;
    _deselect();
  });

  void cancelPlacing() {
    placing = Placing.nothing;
    linkStart = null;
    target = null;
    landsAtStart = false;
    _converting = null;
  }

  /// The placing bar's Cancel: a button that was being turned into a jump
  /// stays a button.
  void cancelByUser() => update(cancelPlacing);

  /// An empty spot tapped: the menu opens there.
  void tapSpot(int page, Offset at) => update(() {
    cancelPlacing();
    _deselect();
    drawer = EditorDrawer.none;
    spot = (page: page, at: at);
    anchor = pointer;
  });

  /// [choice] picked in the spot menu: placed at the spot and selected. A
  /// jump then asks where it lands, unless it's D.C. Returns the jump when
  /// this finished one.
  JumpLink? placeAtSpot(MarkChoice choice, AppLocalizations l10n) {
    final s = spot;
    if (s == null) return null;
    spot = null;
    switch (choice) {
      case JumpChoice(:final tile):
        startLink(tile.defaultName(l10n), landsAtStart: tile.landsAtStart);
        return tapPage(s.page, s.at);
      case ActionChoice(:final action):
        placeButton(action, s.page, s.at, label: '');
        return null;
    }
  }

  /// A jump of this name is placed next: the next tap on the page is its
  /// start.
  void startLink(String name, {bool landsAtStart = false}) => update(() {
    cancelPlacing();
    linkName = name;
    this.landsAtStart = landsAtStart;
    placing = Placing.linkStart;
    _deselect();
  });

  /// Place the selected jump again: its start, then where it lands.
  void replaceLink(JumpLink l) => update(() {
    cancelPlacing();
    target = l;
    placing = Placing.linkStart;
  });

  /// Choose where the selected jump lands again, keeping its start.
  void reaimLink(JumpLink l) => update(() {
    cancelPlacing();
    target = l;
    linkStart = (page: l.from, at: l.at);
    landingPage = l.to;
    placing = Placing.linkLanding;
  });

  /// Offers page [p] for the landing (the page strip).
  void showLanding(int p) => update(() => landingPage = p);

  void selectLink(JumpLink? l) => update(() {
    _deselect();
    selectedLink = l;
    _openCard(l != null);
  });

  void selectButton(PageButton? b, {bool write = false}) => update(() {
    _deselect();
    selectedButton = b;
    writing = write;
    _openCard(b != null);
  });

  /// A card opens beside the tap that selected its mark.
  void _openCard(bool open) {
    if (!open) return;
    spot = null;
    drawer = EditorDrawer.none;
    anchor = pointer;
  }

  /// The selected mark's Change: what tapping it does. A jump stays a
  /// jump (with the new kind's name; D.C. lands at the start), a button
  /// stays a button with another action. Across the two the mark is saved
  /// as the other kind at the same spot, and a button turned into a jump
  /// then asks where it lands. Returns the jump when this finished one.
  JumpLink? changeTo(MarkChoice choice, AppLocalizations l10n) {
    if (selectedLink case final l?) {
      switch (choice) {
        case JumpChoice(:final tile):
          record();
          final was = LinkTile.named(l.label, l10n);
          if (l.label.isEmpty || was != null) l.label = tile.defaultName(l10n);
          if (tile.landsAtStart) {
            l
              ..to = 0
              ..landing = scoreStartLanding;
          }
          changed();
          if (was == LinkTile.dc && !tile.landsAtStart) reaimLink(l);
        case ActionChoice(:final action):
          record();
          marks.links.remove(l);
          final b = PageButton(
            page: l.from,
            at: l.at,
            label: '',
            action: action,
            color: l.color,
            dottedBeat: metronome?.dottedBeat ?? false,
          );
          marks.buttons.add(b);
          update(() {
            _deselect();
            selectedButton = b;
          });
          marks.changed();
      }
      return null;
    }
    final b = selectedButton;
    if (b == null) return null;
    switch (choice) {
      case ActionChoice(:final action):
        if (action == b.action) return null;
        record();
        b.action = action;
        changed();
        return null;
      case JumpChoice(:final tile):
        final start = (page: b.page, at: b.at);
        if (tile.landsAtStart) {
          record();
          marks.buttons.remove(b);
          final l = JumpLink(
            label: tile.defaultName(l10n),
            from: start.page,
            at: start.at,
            to: 0,
            landing: scoreStartLanding,
            color: b.color,
          );
          marks.links.add(l);
          update(() {
            _deselect();
            selectedLink = l;
          });
          marks.changed();
          return l;
        }
        update(() {
          cancelPlacing();
          _deselect();
          linkName = tile.defaultName(l10n);
          linkStart = start;
          landingPage = start.page;
          placing = Placing.linkLanding;
          _converting = b;
        });
        return null;
    }
  }

  /// A tap on page [page] at [at] (page fractions) while placing. Returns
  /// the jump just finished, if this tap finished one.
  JumpLink? tapPage(int page, Offset at) {
    switch (placing) {
      case Placing.nothing:
        return null;
      case Placing.linkStart:
        if (landsAtStart) {
          return _finishLink((page: page, at: at), 0, scoreStartLanding);
        }
        update(() {
          linkStart = (page: page, at: at);
          landingPage = page;
          placing = Placing.linkLanding;
        });
        return null;
      case Placing.linkLanding:
        return _finishLink(linkStart!, page, at);
    }
  }

  JumpLink _finishLink(({int page, Offset at}) start, int page, Offset at) {
    record();
    if (_converting case final b?) marks.buttons.remove(b);
    final JumpLink l;
    if (target case final t?) {
      l = t
        ..from = start.page
        ..at = start.at
        ..to = page
        ..landing = at;
    } else {
      l = JumpLink(
        label: linkName,
        from: start.page,
        at: start.at,
        to: page,
        landing: at,
        color: nextLinkColor(marks.links.length),
      );
      marks.links.add(l);
    }
    update(() {
      cancelPlacing();
      _deselect();
      selectedLink = l;
      // The card opens beside the tap that finished it.
      anchor = pointer;
    });
    marks.changed();
    return l;
  }

  /// Adds a button with action [a] at [at] on [page] and selects it.
  PageButton placeButton(
    ButtonAction a,
    int page,
    Offset at, {
    required String label,
  }) {
    record();
    final b = PageButton(
      page: page,
      at: at,
      label: label,
      action: a,
      dottedBeat: metronome?.dottedBeat ?? false,
    );
    marks.buttons.add(b);
    update(() {
      cancelPlacing();
      _deselect();
      selectedButton = b;
    });
    marks.changed();
    return b;
  }

  /// Keeps the current jumps and buttons for Undo; call before a change.
  void record() {
    _undo.add(_snapshot(marks));
    if (_undo.length > 50) _undo.removeAt(0);
    notifyListeners();
  }

  /// A change to a mark already [record]ed (dragging, typing): saves.
  void changed() {
    marks.changed();
    notifyListeners();
  }

  void undo() {
    if (_converting != null) return cancelByUser();
    if (_undo.isEmpty) return;
    _restore(_undo.removeLast());
  }

  /// Everything back as it was when the editor opened.
  void discard() {
    _undo.clear();
    _restore(_opened);
  }

  void deleteLink(JumpLink l) {
    record();
    marks.links.remove(l);
    update(_deselect);
    marks.changed();
  }

  void deleteButton(PageButton b) {
    record();
    marks.buttons.remove(b);
    update(_deselect);
    marks.changed();
  }

  /// Moves the jump at [from] to [to] (its place once it's taken out).
  void moveLink(int from, int to) {
    if (from == to) return;
    record();
    marks.links.insert(to, marks.links.removeAt(from));
    changed();
  }

  void _restore(Map<String, Object?> snap) {
    final m = marksFromJson(marks.id, snap);
    marks.links
      ..clear()
      ..addAll(m.links);
    marks.buttons
      ..clear()
      ..addAll(m.buttons);
    update(() {
      cancelPlacing();
      spot = null;
      _deselect();
    });
    marks.changed();
  }

  static Map<String, Object?> _snapshot(ScoreMarks m) {
    final j = marksToJson(m);
    return {'links': j['links'], 'buttons': j['buttons']};
  }
}
