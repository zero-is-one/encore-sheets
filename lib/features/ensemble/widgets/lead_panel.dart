import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../ensemble_peer.dart';
import 'qr_pattern.dart';

/// Leading a session: the code and a QR to scan, who's following (each
/// with its page, or the score it asks for: [onSendCopy]), and End
/// session. When [live] is false, Start session and Remote control.
class LeadPanel extends StatelessWidget {
  const LeadPanel({
    required this.code,
    required this.live,
    required this.onStart,
    required this.onEnd,
    required this.onRemote,
    required this.onSendCopy,
    this.followers = const [],
    super.key,
  });

  final List<EnsemblePeer> followers;
  final VoidCallback onRemote;
  final ValueChanged<EnsemblePeer> onSendCopy;

  final String code;
  final bool live;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!live) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.ensembleLeadIntro,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textTertiary,
              ),
            ),
            const SizedBox(height: 12),
            AmberButton(
              label: l10n.ensembleStartSession,
              icon: TablerIcons.broadcast,
              height: 44,
              radius: 12,
              fontSize: 14,
              expand: true,
              onTap: onStart,
            ),
            const SizedBox(height: 10),
            SoftButton(
              label: l10n.ensembleRemoteControl,
              icon: TablerIcons.device_remote,
              height: 44,
              radius: 12,
              onTap: onRemote,
            ),
            const SizedBox(height: 6),
            Text(
              l10n.ensembleRemoteControlHint,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textMuted,
              ),
            ),
          ],
        ),
      );
    }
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
                      color: EncoreColors.amber,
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
              QrPattern(data: ensembleLink(code)),
            ],
          ),
        ),
        SettingsGroup(
          title: l10n.ensembleFollowersHeading(followers.length),
          rows: [
            if (followers.isEmpty)
              SettingsRow(
                icon: TablerIcons.wifi,
                label: l10n.ensembleWaitingForFollowers,
              ),
            for (final p in followers)
              if (p.wants case final want?)
                SettingsRow(
                  icon: TablerIcons.file_download,
                  label: '${p.name} · ${l10n.ensembleWantsCopy(want.title)}',
                  action: p.sending ? '…' : l10n.ensembleSendCopy,
                  onTap: p.sending ? null : () => onSendCopy(p),
                )
              else
                SettingsRow(
                  icon: p.status.portrait
                      ? TablerIcons.device_tablet
                      : TablerIcons.device_ipad_horizontal,
                  label: p.name,
                  value: p.status.pages == 0
                      ? null
                      : l10n.ensembleFollowerPage(p.status.page + 1),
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
