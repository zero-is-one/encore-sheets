import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import 'side_picker.dart';
import 'switch_tile.dart';

/// Following a session, from this tablet's side: what it takes from the
/// leader (page turns, score changes), being the other page of the
/// leader's spread and on which side, and Leave session. When the leader
/// is on a score this library lacks ([missingTitle]), Ask for a copy.
class FollowPanel extends StatelessWidget {
  const FollowPanel({
    required this.leader,
    required this.pages,
    required this.scores,
    required this.spread,
    required this.rightPage,
    required this.onPages,
    required this.onScores,
    required this.onSpread,
    required this.onSide,
    required this.onShowPage,
    required this.onAskForCopy,
    required this.onLeave,
    this.missingTitle,
    this.status,
    super.key,
  });

  /// The leader's device name, for the side pictures.
  final String leader;
  final bool pages;
  final bool scores;
  final bool spread;
  final bool rightPage;
  final String? missingTitle;

  /// How the leader's scores are coming along (`SharingStatus`).
  final Widget? status;
  final VoidCallback onPages;
  final VoidCallback onScores;
  final VoidCallback onSpread;
  final ValueChanged<bool> onSide;
  final VoidCallback onShowPage;
  final VoidCallback onAskForCopy;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?status,
        if (missingTitle case final title?) ...[
          const SizedBox(height: 16),
          Text(
            l10n.ensembleNoCopyHere(title),
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
          const SizedBox(height: 8),
          SoftButton(
            label: l10n.ensembleAskForCopy,
            icon: TablerIcons.file_download,
            height: 40,
            radius: 12,
            onTap: onAskForCopy,
          ),
        ],
        SettingsGroup(
          title: l10n.ensembleOnThisTablet,
          rows: [
            SettingsRow(
              icon: TablerIcons.book_2,
              label: l10n.ensembleTurnPagesWithLeader,
              toggle: pages,
              onToggle: onPages,
            ),
            SettingsRow(
              icon: TablerIcons.music,
              label: l10n.ensembleOpenLeaderScores,
              toggle: scores,
              onToggle: onScores,
            ),
            SwitchTile(
              icon: TablerIcons.columns_2,
              label: l10n.ensembleBeOtherPage,
              subtitle: l10n.ensembleBeOtherPageHint,
              value: spread,
              onToggle: onSpread,
            ),
            if (spread)
              Padding(
                padding: const EdgeInsets.all(8),
                child: SidePicker(
                  leader: leader,
                  right: rightPage,
                  onPick: onSide,
                ),
              ),
          ],
        ),
        if (spread) ...[
          const SizedBox(height: 12),
          AmberButton(
            label: l10n.ensembleShowMyPage,
            icon: TablerIcons.columns_2,
            height: 44,
            radius: 12,
            fontSize: 14,
            expand: true,
            onTap: onShowPage,
          ),
        ],
        const SizedBox(height: 14),
        Center(
          child: SoftButton(
            label: l10n.ensembleLeaveSession,
            icon: TablerIcons.logout,
            height: 42,
            radius: 12,
            onTap: onLeave,
          ),
        ),
      ],
    );
  }
}
