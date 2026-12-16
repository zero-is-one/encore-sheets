import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../shared/ensemble_prefs.dart';
import 'switch_tile.dart';

/// Asked before leading: does everyone read the leader's version, or their
/// own part? And of the scores the leader sends: do their markings go
/// along, and may players keep them? Opens on the last answers ([prefs])
/// and remembers these.
class StartPanel extends StatefulWidget {
  const StartPanel({
    required this.prefs,
    required this.onStart,
    this.inSetlist = false,
    super.key,
  });

  final EnsemblePrefs prefs;

  /// Start session, with [prefs] as chosen.
  final VoidCallback onStart;

  /// Leading from a setlist: all of it is sent.
  final bool inSetlist;

  @override
  State<StartPanel> createState() => _StartPanelState();
}

class _StartPanelState extends State<StartPanel> {
  void _set(VoidCallback change) {
    setState(change);
    widget.prefs.save();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = widget.prefs;
    final mine = p.reads == EnsembleReads.leaders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Choice(
          same: true,
          title: l10n.ensembleMyVersion,
          hint: widget.inSetlist
              ? l10n.ensembleMyVersionSetlistHint
              : l10n.ensembleMyVersionHint,
          selected: mine,
          onTap: () => _set(() => p.reads = EnsembleReads.leaders),
        ),
        const SizedBox(height: 10),
        _Choice(
          same: false,
          title: l10n.ensembleOwnPart,
          hint: l10n.ensembleOwnPartHint,
          selected: !mine,
          onTap: () => _set(() => p.reads = EnsembleReads.own),
        ),
        SettingsGroup(
          title: mine
              ? l10n.ensembleSendingHeading
              : l10n.ensembleCopiesHeading,
          rows: [
            SwitchTile(
              icon: TablerIcons.pencil,
              label: l10n.ensembleIncludeMarkings,
              subtitle: l10n.ensembleIncludeMarkingsHint,
              value: p.markings,
              onToggle: () => _set(() => p.markings = !p.markings),
            ),
            SwitchTile(
              icon: TablerIcons.download,
              label: l10n.ensembleKeepScores,
              subtitle: p.keep
                  ? l10n.ensembleKeepScoresOn
                  : l10n.ensembleKeepScoresOff,
              value: p.keep,
              onToggle: () => _set(() => p.keep = !p.keep),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AmberButton(
          label: l10n.ensembleStartSession,
          icon: TablerIcons.broadcast,
          height: 46,
          radius: 12,
          fontSize: 14,
          expand: true,
          onTap: widget.onStart,
        ),
      ],
    );
  }
}

/// One of the two answers: a card that's selected or not.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.same,
    required this.title,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  /// The pictured player's tablet shows what the leader's does.
  final bool same;
  final String title;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Container(
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? EncoreColors.amber : EncoreColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Tap(
          onTap: onTap,
          radius: 16,
          color: EncoreColors.fill,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Row(
                  spacing: 4,
                  children: [
                    const _Tablet(icon: TablerIcons.music, amber: true),
                    _Tablet(
                      icon: same ? TablerIcons.music : TablerIcons.file_music,
                      amber: same,
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: EncoreText.sans(
                          size: TextSize.subhead,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        hint,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Tablet extends StatelessWidget {
  const _Tablet({required this.icon, required this.amber});

  final IconData icon;

  /// It reads what the leader reads.
  final bool amber;

  @override
  Widget build(BuildContext context) {
    final color = amber ? EncoreColors.amber : EncoreColors.textTertiary;
    return Container(
      width: 28,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: AppIcon(icon, size: 14, color: color),
    );
  }
}
