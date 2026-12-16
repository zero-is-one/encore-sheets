import 'package:flutter/widgets.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/l10n/l10n.dart';
import '../practice/practice_tool.dart';
import '../widgets/reader_tools.dart';
import 'app_prefs.dart';

/// Reader actions kept together under one line that opens, so the list of
/// actions stays short.
enum ReaderActionGroup {
  /// Open a tool: each action opens its tool, and closes it again.
  tools(TablerIcons.tool),

  /// The reader's tabs, as the tab bar handles them.
  tabs(TablerIcons.browser);

  const ReaderActionGroup(this.icon);
  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    tools => l10n.settingsActionGroupTools,
    tabs => l10n.settingsActionGroupTabs,
  };
}

/// Where an action stands in the list, and the tool it opens.
extension GroupedReaderAction on ReaderAction {
  ReaderActionGroup? get group => switch (this) {
    ReaderAction.openTuner ||
    ReaderAction.openTone ||
    ReaderAction.openMetronome ||
    ReaderAction.openAudio ||
    ReaderAction.openNotes ||
    ReaderAction.recordTake ||
    ReaderAction.openPiano ||
    ReaderAction.openSearch ||
    ReaderAction.openFind ||
    ReaderAction.openCrop ||
    ReaderAction.openButtons ||
    ReaderAction.openShare ||
    ReaderAction.openPresent ||
    ReaderAction.openEnsemble => ReaderActionGroup.tools,
    ReaderAction.nextTab ||
    ReaderAction.previousTab ||
    ReaderAction.newTab ||
    ReaderAction.closeTab => ReaderActionGroup.tabs,
    _ => null,
  };

  /// The Tools menu's tool this action opens: it is offered
  /// ([ReaderTool.available]) and locked as it is there.
  ReaderTool? get tool => switch (this) {
    ReaderAction.openPiano => ReaderTool.piano,
    ReaderAction.openFind => ReaderTool.find,
    ReaderAction.openCrop => ReaderTool.crop,
    ReaderAction.openButtons => ReaderTool.actionButtons,
    ReaderAction.openShare => ReaderTool.share,
    ReaderAction.openPresent => ReaderTool.present,
    ReaderAction.openEnsemble => ReaderTool.ensemble,
    _ => null,
  };

  /// The practice tool whose panel this action opens.
  PracticeTool? get practiceTool => switch (this) {
    ReaderAction.openTuner => PracticeTool.tuner,
    ReaderAction.openTone => PracticeTool.tone,
    ReaderAction.openMetronome => PracticeTool.metronome,
    ReaderAction.openAudio => PracticeTool.audio,
    ReaderAction.openNotes => PracticeTool.notes,
    _ => null,
  };
}

/// What an action that opens a tool does now ([toolStep]).
enum ToolStep { open, close, locked, nothing }

/// An [open] tool closes. Otherwise it opens, unless it isn't [available]
/// here, something else has the page ([busy]), or Restrictions have it
/// [locked] (which the reader says).
ToolStep toolStep({
  required bool open,
  required bool busy,
  bool available = true,
  bool locked = false,
}) => open
    ? ToolStep.close
    : busy || !available
    ? ToolStep.nothing
    : locked
    ? ToolStep.locked
    : ToolStep.open;

/// Neighbouring actions of one group, or a run of actions in none.
typedef ActionSection<T> = ({ReaderActionGroup? group, List<T> actions});

/// [actions], in order, split where the group changes. Without [groupOf]
/// they are one run.
List<ActionSection<T>> actionSections<T>(
  Iterable<T> actions,
  ReaderActionGroup? Function(T)? groupOf,
) {
  final sections = <ActionSection<T>>[];
  for (final a in actions) {
    final group = groupOf?.call(a);
    if (sections.isEmpty || sections.last.group != group) {
      sections.add((group: group, actions: []));
    }
    sections.last.actions.add(a);
  }
  return sections;
}
