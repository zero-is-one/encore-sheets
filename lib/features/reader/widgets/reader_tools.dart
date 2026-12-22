import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/window_mode.dart';
import '../../face/face_turner.dart';
import '../settings/app_prefs.dart';

/// A group of tools in the reader's Tools menu, in menu order.
enum ReaderToolGroup {
  thisScore,
  perform,
  practice,
  library;

  /// The group's label in the menu.
  String label(AppLocalizations l10n) => switch (this) {
    thisScore => l10n.toolsGroupThisScore,
    perform => l10n.toolsGroupPerform,
    practice => l10n.toolsGroupPractice,
    library => l10n.toolsGroupLibrary,
  };
}

/// Every tool in the reader's Tools menu, in menu order, with its group
/// and what a shared-device passcode can lock it under.
enum ReaderTool {
  annotate(TablerIcons.brush, null, LockedTool.annotate),
  find(TablerIcons.search, ReaderToolGroup.thisScore, null),
  share(TablerIcons.share, ReaderToolGroup.thisScore, LockedTool.share),
  print(TablerIcons.printer, ReaderToolGroup.thisScore, null),
  crop(TablerIcons.crop, ReaderToolGroup.thisScore, LockedTool.crop),
  rearrange(
    TablerIcons.stack_2,
    ReaderToolGroup.thisScore,
    LockedTool.rearrange,
  ),
  actionButtons(
    TablerIcons.link,
    ReaderToolGroup.thisScore,
    LockedTool.actionButtons,
  ),
  display(TablerIcons.layout_columns, ReaderToolGroup.perform, null),
  faceGestures(TablerIcons.face_id, ReaderToolGroup.perform, null),
  present(TablerIcons.cast, ReaderToolGroup.perform, LockedTool.present),
  ensemble(TablerIcons.users, ReaderToolGroup.perform, LockedTool.ensemble),
  piano(TablerIcons.piano, ReaderToolGroup.practice, null),
  logbook(TablerIcons.notebook, ReaderToolGroup.practice, null),
  sync(TablerIcons.cloud, ReaderToolGroup.library, LockedTool.sync),
  backup(TablerIcons.history, ReaderToolGroup.library, null),
  ai(TablerIcons.sparkles, ReaderToolGroup.library, LockedTool.ai),
  trash(TablerIcons.trash, ReaderToolGroup.library, null);

  const ReaderTool(this.icon, this.group, this.lock);
  final IconData icon;

  /// Group in the menu; null for Annotate, which the top bar's pen opens,
  /// so the menu has no row for it.
  final ReaderToolGroup? group;
  final LockedTool? lock;

  /// The tool's name in the menu.
  String label(AppLocalizations l10n) => switch (this) {
    annotate => l10n.toolsAnnotate,
    display => l10n.toolsDisplay,
    find => l10n.toolsFind,
    actionButtons => l10n.toolsActionButtons,
    rearrange => l10n.toolsRearrange,
    crop => l10n.toolsCrop,
    share => l10n.commonShare,
    print => l10n.toolsPrint,
    present => l10n.toolsPresent,
    piano => l10n.practiceToolPiano,
    faceGestures => l10n.settingsFaceGestures,
    logbook => l10n.toolsLogbook,
    ensemble => l10n.toolsEnsemble,
    backup => l10n.toolsBackup,
    trash => l10n.toolsTrash,
    sync => l10n.toolsSync,
    ai => l10n.settingsAiConnections,
  };

  bool get locked => lock != null && Restrictions.shared.locksTool(lock!);

  /// Offered here: a score window (which only reads the library) leaves out
  /// the tools that edit the score or the library, and those that run
  /// beside the main app (Present, Ensemble, the Logbook). Face gestures
  /// only where faces can be read ([FaceTurner.supported]).
  bool get available =>
      (!WindowMode.scoreWindow || _inScoreWindows.contains(this)) &&
      (this != faceGestures || FaceTurner.shared.supported);

  static const _inScoreWindows = {display, find, share, print, piano};
}

/// How many pinned tools sit side by side; more wrap onto new rows.
const pinnedToolsPerRow = 3;

/// Pinned until the user changes them.
const defaultPinnedTools = [
  ReaderTool.display,
  ReaderTool.share,
  ReaderTool.backup,
];

/// Tools pinned to the top of the Tools menu (long-press a row), in the
/// order pinned, any number of them. Saved with the preferences.
final pinnedTools = ValueNotifier<List<ReaderTool>>(defaultPinnedTools);

/// Pins [t] after the others, or unpins it if pinned.
void togglePin(ReaderTool t) {
  final pins = [...pinnedTools.value];
  if (!pins.remove(t)) {
    pins.add(t);
  }
  pinnedTools.value = pins;
}

/// [pins] with [t] moved to [index] (clamped), the others keeping their
/// order. [pins] itself is left as it was.
List<ReaderTool> movedPin(List<ReaderTool> pins, ReaderTool t, int index) {
  final out = [...pins]..remove(t);
  return out..insert(index.clamp(0, out.length), t);
}

/// Saves the pins' new order, [shown]: those the menu shows. The others
/// (not on this device, or in a score window) keep their places.
void reorderPins(List<ReaderTool> shown) {
  final pins = pinnedTools.value;
  final next = shown.where(pins.contains).iterator;
  pinnedTools.value = [
    for (final t in pins)
      if (shown.contains(t) && next.moveNext()) next.current else t,
  ];
}

/// [pinnedTools] as saved in `prefs.json`: the tools' names.
List<String> pinnedToolsToJson() => [for (final t in pinnedTools.value) t.name];

/// Sets [pinnedTools] from saved names, skipping any no longer known;
/// nothing saved yet pins [defaultPinnedTools].
void pinnedToolsFromJson(Object? names) {
  if (names is! List) {
    pinnedTools.value = defaultPinnedTools;
    return;
  }
  final byName = {
    ...ReaderTool.values.asNameMap(),
    // Links and Buttons became one tool.
    'links': ReaderTool.actionButtons,
    'buttons': ReaderTool.actionButtons,
  };
  pinnedTools.value = <ReaderTool>{for (final n in names) ?byName[n]}.toList();
}
