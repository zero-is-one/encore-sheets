import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import 'score_marks.dart';
import 'score_marks_json.dart';

/// Which page of the Links & Buttons panel shows when nothing is
/// selected: everything in the score, the Add page, or the pedal and how
/// links look. A selected link or button shows its settings instead.
enum PanelView { list, add, pedal }

/// The kinds of link the Add page offers: what each is called at first
/// and where it lands.
enum LinkTile {
  repeat(TablerIcons.repeat),
  sign(TablerIcons.corner_up_left),
  dc(TablerIcons.arrow_bar_to_up),
  coda(TablerIcons.circle_plus),
  anywhere(TablerIcons.arrows_split);

  const LinkTile(this.icon);

  final IconData icon;

  /// D.C. goes back to the top of the first page, so it needs no second
  /// tap.
  bool get landsAtStart => this == dc;

  String label(AppLocalizations l10n) => switch (this) {
    repeat => l10n.marksLinkTileRepeat,
    sign => l10n.marksLinkTileDs,
    dc => l10n.marksLinkTileDc,
    coda => l10n.marksLinkTileCoda,
    anywhere => l10n.marksLinkTileAnywhere,
  };

  /// Where a link of this kind lands, under its name on the Add page.
  String hint(AppLocalizations l10n) => switch (this) {
    repeat => l10n.marksLinkHintRepeat,
    sign => l10n.marksLinkHintDs,
    dc => l10n.marksLinkHintDc,
    coda => l10n.marksLinkHintCoda,
    anywhere => l10n.marksLinkHintAnywhere,
  };

  /// The first name of a link made from this tile.
  String defaultName(AppLocalizations l10n) => switch (this) {
    repeat => l10n.marksLinkNameRepeat,
    sign => l10n.marksLinkNameSign,
    dc => l10n.marksLinkNameDc,
    coda => l10n.marksLinkNameCoda,
    anywhere => l10n.marksLinkNameAnywhere,
  };
}

/// Where a link that lands at the start of the score lands: the top
/// corner of the first page.
const scoreStartLanding = Offset(0.06, 0.05);

/// What a tap on the page does while the panel is open.
enum Placing {
  nothing,

  /// A new link's start (or a link being placed again).
  linkStart,

  /// Where a link lands: a new one, one placed again, or one re-aimed.
  linkLanding,

  /// A new button with [ActionButtonsEditor.arming]'s action.
  button,
}

/// What can be dragged from the Add page onto the page.
sealed class TileDrop {
  const TileDrop();
}

class LinkTileDrop extends TileDrop {
  const LinkTileDrop(this.tile);
  final LinkTile tile;
}

class ButtonTileDrop extends TileDrop {
  const ButtonTileDrop(this.action);
  final ButtonAction action;
}

/// The Links & Buttons panel's state (opened from Tools): which page of
/// it shows, what a tap on the page places, the selected link or button,
/// and undo for everything changed since it opened. Links and buttons
/// live in [marks].
class ActionButtonsEditor extends ChangeNotifier {
  ActionButtonsEditor(this.marks) : _opened = _snapshot(marks);

  final ScoreMarks marks;
  final Map<String, Object?> _opened;
  final List<Map<String, Object?>> _undo = [];

  PanelView view = PanelView.list;
  Placing placing = Placing.nothing;

  /// The new button's action while [placing] a button.
  ButtonAction? arming;

  /// A new link's name, from its tile.
  String linkName = '';

  /// The new link lands at the start of the score (D.C.): its start is
  /// the only tap.
  bool landsAtStart = false;

  /// A new (or re-placed) link's start, once tapped.
  ({int page, Offset at})? linkStart;

  /// The page offered for the landing while [Placing.linkLanding]: the
  /// start's page at first, then the one picked in the page strip.
  int landingPage = 0;

  /// The link being placed again or re-aimed (null: a new one).
  JumpLink? target;

  JumpLink? selectedLink;
  PageButton? selectedButton;

  bool get canUndo => _undo.isNotEmpty;

  /// Something changed since the panel opened.
  bool get edited => canUndo;

  /// A link or button is selected: the panel shows its settings.
  bool get hasSelection => selectedLink != null || selectedButton != null;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void show(PanelView v) => update(() {
    view = v;
    cancelPlacing();
    selectedLink = null;
    selectedButton = null;
  });

  /// The panel's back arrow: from a selection's settings, or the Add or
  /// pedal page, to the list.
  void back() => show(PanelView.list);

  void cancelPlacing() {
    placing = Placing.nothing;
    arming = null;
    linkStart = null;
    target = null;
    landsAtStart = false;
  }

  /// A link kind picked: the next tap on the page is the link's start.
  void startLink(String name, {bool landsAtStart = false}) => update(() {
    cancelPlacing();
    linkName = name;
    this.landsAtStart = landsAtStart;
    placing = Placing.linkStart;
    selectedButton = null;
  });

  /// A button action picked: the next tap on the page places it.
  void armButton(ButtonAction a) => update(() {
    final again = placing == Placing.button && arming == a;
    cancelPlacing();
    if (again) return;
    arming = a;
    placing = Placing.button;
    selectedLink = null;
  });

  /// Place the selected link again: its start, then where it lands.
  void replaceLink(JumpLink l) => update(() {
    cancelPlacing();
    target = l;
    placing = Placing.linkStart;
  });

  /// Choose where the selected link lands again, keeping its start.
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
    selectedLink = l;
    selectedButton = null;
  });

  void selectButton(PageButton? b) => update(() {
    selectedButton = b;
    selectedLink = null;
  });

  /// A tap on page [page] at [at] (page fractions) while placing. Returns
  /// the link just finished, if this tap finished one.
  JumpLink? tapPage(int page, Offset at, {required String buttonLabel}) {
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
      case Placing.button:
        final a = arming!;
        placeButton(a, page, at, label: buttonLabel);
        return null;
    }
  }

  JumpLink _finishLink(({int page, Offset at}) start, int page, Offset at) {
    record();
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
      view = PanelView.list;
      selectedLink = l;
      selectedButton = null;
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
    final b = PageButton(page: page, at: at, label: label, action: a);
    marks.buttons.add(b);
    update(() {
      cancelPlacing();
      view = PanelView.list;
      selectedButton = b;
      selectedLink = null;
    });
    marks.changed();
    return b;
  }

  /// A link kind dropped on the page: its start is where it landed.
  /// Returns the link, when that finished it (D.C.).
  JumpLink? dropLinkTile(
    String name,
    int page,
    Offset at, {
    bool landsAtStart = false,
  }) {
    startLink(name, landsAtStart: landsAtStart);
    return tapPage(page, at, buttonLabel: '');
  }

  /// Keeps the current links and buttons for Undo; call before a change.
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
    if (_undo.isEmpty) return;
    _restore(_undo.removeLast());
  }

  /// Everything back as it was when the panel opened.
  void discard() {
    _undo.clear();
    _restore(_opened);
  }

  void deleteLink(JumpLink l) {
    record();
    marks.links.remove(l);
    update(() => selectedLink = null);
    marks.changed();
  }

  void deleteButton(PageButton b) {
    record();
    marks.buttons.remove(b);
    update(() => selectedButton = null);
    marks.changed();
  }

  /// Moves the link at [from] to [to] (its place once it's taken out).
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
      selectedLink = null;
      selectedButton = null;
    });
    marks.changed();
  }

  static Map<String, Object?> _snapshot(ScoreMarks m) {
    final j = marksToJson(m);
    return {'links': j['links'], 'buttons': j['buttons']};
  }
}
