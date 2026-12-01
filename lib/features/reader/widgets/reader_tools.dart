import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/app_prefs.dart';

/// Every tool in the reader's Tools menu, with its group and what a
/// shared-device passcode can lock it under.
enum ReaderTool {
  annotate('Annotate', TablerIcons.brush, null, Restriction.annotations),
  display('Display', TablerIcons.adjustments_horizontal, 'View & share', null),
  present('Present', TablerIcons.cast, 'View & share', Restriction.connections),
  share('Share', TablerIcons.share, 'View & share', Restriction.importShare),
  find('Find in score', TablerIcons.search, 'This score', null),
  links('Links', TablerIcons.link, 'This score', Restriction.annotations),
  buttons(
    'Buttons',
    TablerIcons.hand_finger,
    'This score',
    Restriction.annotations,
  ),
  rearrange(
    'Rearrange',
    TablerIcons.stack_2,
    'This score',
    Restriction.annotations,
  ),
  crop('Crop', TablerIcons.crop, 'This score', Restriction.annotations),
  cue('Cue', TablerIcons.player_play, 'Practice', null),
  logbook('Logbook', TablerIcons.notebook, 'Practice', null),
  ensemble('Ensemble', TablerIcons.users, 'Practice', Restriction.connections),
  backup('Backup', TablerIcons.history, 'Library', null),
  trash('Trash', TablerIcons.trash, 'Library', null),
  sync('Sync', TablerIcons.cloud, 'Library', Restriction.connections);

  const ReaderTool(this.label, this.icon, this.group, this.restriction);
  final String label;
  final IconData icon;

  /// Group label in the menu; null for Annotate, which the top bar's pen
  /// opens, so the menu only shows it in a search.
  final String? group;
  final Restriction? restriction;

  bool get locked =>
      restriction != null && Restrictions.shared.locks(restriction!);

  static const groups = ['View & share', 'This score', 'Practice', 'Library'];
}

/// Tools pinned to the top of the Tools menu (long-press a row), for this
/// run of the app.
final pinnedTools = ValueNotifier<List<ReaderTool>>([]);

void togglePin(ReaderTool t) {
  final pins = [...pinnedTools.value];
  pins.contains(t) ? pins.remove(t) : pins.add(t);
  pinnedTools.value = pins;
}
