import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import 'score_marks.dart';
import 'score_marks_json.dart';

/// The two tabs of the Links & Buttons panel.
enum ActionTab { links, buttons }

/// Ready-made links offered as tiles: what each is called at first.
enum LinkTile {
  repeat,
  sign,
  coda,
  anywhere;

  String label(AppLocalizations l10n) => switch (this) {
    repeat => l10n.marksLinkTileRepeat,
    sign => l10n.marksLinkTileSign,
    coda => l10n.marksLinkTileCoda,
    anywhere => l10n.marksLinkTileAnywhere,
  };

  /// The first name of a link made from this tile.
  String defaultName(AppLocalizations l10n) => switch (this) {
    repeat => l10n.marksLinkNameRepeat,
    sign => l10n.marksLinkNameSign,
    coda => l10n.marksLinkNameCoda,
    anywhere => l10n.marksLinkNameAnywhere,
  };
}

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

/// What can be dragged from a tile onto the page.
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

/// The Links & Buttons panel's state (opened from Tools): the tab, what a
/// tap on the page places, the selected link or button, and undo for
/// everything changed since it opened. Links and buttons live in [marks].
class ActionButtonsEditor extends ChangeNotifier {
  ActionButtonsEditor(this.marks) : _opened = _snapshot(marks);

  final ScoreMarks marks;
  final Map<String, Object?> _opened;
  final List<Map<String, Object?>> _undo = [];

  ActionTab tab = ActionTab.links;
  Placing placing = Placing.nothing;

  /// The new button's action while [placing] a button.
  ButtonAction? arming;

  /// A new link's name, from its tile.
  String linkName = '';

  /// A new (or re-placed) link's start, once tapped.
  ({int page, Offset at})? linkStart;

  /// The link being placed again or re-aimed (null: a new one).
  JumpLink? target;

  JumpLink? selectedLink;
  PageButton? selectedButton;

  bool get canUndo => _undo.isNotEmpty;

  /// Something changed since the panel opened.
  bool get edited => canUndo;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void showTab(ActionTab t) => update(() {
    tab = t;
    cancelPlacing();
  });

  void cancelPlacing() {
    placing = Placing.nothing;
    arming = null;
    linkStart = null;
    target = null;
  }

  /// A link tile tapped: the next tap on the page is the link's start.
  void startLink(String name) => update(() {
    cancelPlacing();
    linkName = name;
    placing = Placing.linkStart;
    selectedButton = null;
  });

  /// A button tile tapped: the next tap on the page places it.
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
    placing = Placing.linkLanding;
  });

  void selectLink(JumpLink? l) => update(() {
    selectedLink = l;
    selectedButton = null;
    if (l != null) tab = ActionTab.links;
  });

  void selectButton(PageButton? b) => update(() {
    selectedButton = b;
    selectedLink = null;
    if (b != null) tab = ActionTab.buttons;
  });

  /// A tap on page [page] at [at] (page fractions) while placing. Returns
  /// the link just finished, if this tap finished one.
  JumpLink? tapPage(int page, Offset at, {required String buttonLabel}) {
    switch (placing) {
      case Placing.nothing:
        return null;
      case Placing.linkStart:
        update(() {
          linkStart = (page: page, at: at);
          placing = Placing.linkLanding;
        });
        return null;
      case Placing.linkLanding:
        final start = linkStart!;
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
          selectedLink = l;
          selectedButton = null;
        });
        marks.changed();
        return l;
      case Placing.button:
        final a = arming!;
        placeButton(a, page, at, label: buttonLabel);
        return null;
    }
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
      selectedButton = b;
      selectedLink = null;
      tab = ActionTab.buttons;
    });
    marks.changed();
    return b;
  }

  /// A link tile dropped on the page: its start is where it landed.
  void dropLinkTile(String name, int page, Offset at) => update(() {
    cancelPlacing();
    linkName = name;
    linkStart = (page: page, at: at);
    placing = Placing.linkLanding;
    tab = ActionTab.links;
  });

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
