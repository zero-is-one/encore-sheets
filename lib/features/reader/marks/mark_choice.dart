import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import 'score_marks.dart';

/// The kinds of jump the action picker offers under "Go somewhere": what
/// each is called at first and where it lands.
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

  /// Where a jump of this kind lands.
  String hint(AppLocalizations l10n) => switch (this) {
    repeat => l10n.marksLinkHintRepeat,
    sign => l10n.marksLinkHintDs,
    dc => l10n.marksLinkHintDc,
    coda => l10n.marksLinkHintCoda,
    anywhere => l10n.marksLinkHintAnywhere,
  };

  /// The first name of a jump made from this tile.
  String defaultName(AppLocalizations l10n) => switch (this) {
    repeat => l10n.marksLinkNameRepeat,
    sign => l10n.marksLinkNameSign,
    dc => l10n.marksLinkNameDc,
    coda => l10n.marksLinkNameCoda,
    anywhere => l10n.marksLinkNameAnywhere,
  };

  /// The tile a jump named [name] was made from, if its name is still one
  /// of the first names.
  static LinkTile? named(String name, AppLocalizations l10n) {
    for (final t in values) {
      if (t.defaultName(l10n) == name) return t;
    }
    return null;
  }
}

/// What tapping a mark does, as the picker offers it: go somewhere (a
/// jump, kept as a [JumpLink]) or do something (a [PageButton]'s action).
/// Users choose between these in one list; the two are only different in
/// how they're saved.
sealed class MarkChoice {
  const MarkChoice();
}

class JumpChoice extends MarkChoice {
  const JumpChoice(this.tile);
  final LinkTile tile;

  @override
  bool operator ==(Object other) => other is JumpChoice && other.tile == tile;

  @override
  int get hashCode => tile.hashCode;
}

class ActionChoice extends MarkChoice {
  const ActionChoice(this.action);
  final ButtonAction action;

  @override
  bool operator ==(Object other) =>
      other is ActionChoice && other.action == action;

  @override
  int get hashCode => action.hashCode;
}

/// The actions offered under "Do something", in their groups' order. Go
/// to page is left out: Go to (a jump) does the same and more. Buttons
/// saved with it keep working.
final pickableActions = [
  for (final g in ActionGroup.values)
    for (final a in g.actions)
      if (a != ButtonAction.page) a,
];
