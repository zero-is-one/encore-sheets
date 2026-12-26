import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../ensemble_peer.dart';
import '../net/ensemble_invite.dart';
import '../shared/ensemble_prefs.dart';
import 'invite_qr.dart';

/// Leading a session: the code and a QR to scan, who's following (each
/// with its page, or the score it asks for: [onSendCopy]), and End
/// session.
class LeadPanel extends StatelessWidget {
  const LeadPanel({
    required this.code,
    required this.onEnd,
    required this.onSendCopy,
    required this.invite,
    this.reads = EnsembleReads.own,
    this.mayKeep = false,
    this.followers = const [],
    super.key,
  });

  /// What everyone reads, and whether copies may be kept (what decides if
  /// a player with an older version can get one).
  final EnsembleReads reads;
  final bool mayKeep;

  final List<EnsemblePeer> followers;
  final ValueChanged<EnsemblePeer> onSendCopy;

  final String code;

  /// What the QR code holds now.
  final Future<EnsembleInvite> Function() invite;
  final VoidCallback onEnd;

  /// How far a connected player is: with the scores first, then the page.
  String? _standing(AppLocalizations l10n, EnsemblePeer p) {
    final shared = reads == EnsembleReads.leaders;
    if (shared && !p.beats) return l10n.ensembleOlderFollower;
    if (p.full) return l10n.ensembleNoSpaceThere;
    if (p.total > 0 && !p.hasAll) {
      return l10n.ensembleSomeReady(p.ready, p.total);
    }
    if (p.status.different) return l10n.ensembleDifferentVersion;
    if (shared && p.hasAll) return l10n.ensembleReady;
    if (p.status.pages == 0) return null;
    return l10n.ensembleFollowerPage(p.status.page + 1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: EncoreColors.fill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceAround,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 20,
            runSpacing: 16,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.ensembleSessionCodeHeading,
                    style: EncoreText.label(),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    code,
                    style: EncoreText.sans(
                      size: TextSize.numeral,
                      weight: FontWeight.w700,
                      letterSpacing: 6,
                      color: EncoreColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.ensembleSessionCodeHint,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ],
              ),
              InviteQr(key: ValueKey(code), code: code, invite: invite),
            ],
          ),
        ),
        SettingsGroup(
          title: reads == EnsembleReads.leaders
              ? l10n.ensembleReadingHeading(followers.length)
              : l10n.ensembleFollowersHeading(followers.length),
          rows: [
            if (followers.isEmpty)
              SettingsRow(
                icon: TablerIcons.wifi,
                label: l10n.ensembleWaitingForFollowers,
              ),
            for (final p in followers)
              if (!p.connected)
                SettingsRow(
                  icon: TablerIcons.wifi_off,
                  label: p.name,
                  value: l10n.ensembleReconnecting,
                )
              else if (p.wants case final want?)
                p.beats || mayKeep
                    ? SettingsRow(
                        icon: TablerIcons.file_download,
                        label:
                            '${p.name} · ${l10n.ensembleWantsCopy(want.title)}',
                        action: p.sending ? '…' : l10n.ensembleSendCopy,
                        onTap: p.sending ? null : () => onSendCopy(p),
                      )
                    : SettingsRow(
                        icon: TablerIcons.file_download,
                        label:
                            '${p.name} · ${l10n.ensembleWantsCopy(want.title)}',
                        value: l10n.ensembleOlderFollower,
                      )
              else
                SettingsRow(
                  icon: p.status.portrait
                      ? TablerIcons.device_tablet
                      : TablerIcons.device_ipad_horizontal,
                  label: p.name,
                  value: _standing(l10n, p),
                ),
          ],
        ),
        const SizedBox(height: 14),
        Center(
          child: SoftButton(
            label: l10n.ensembleEndSession,
            icon: TablerIcons.x,
            height: 42,
            radius: 12,
            onTap: onEnd,
          ),
        ),
      ],
    );
  }
}
