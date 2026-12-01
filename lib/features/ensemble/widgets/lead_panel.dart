import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import 'qr_pattern.dart';

/// Leading a session: the code and a QR to scan, who's following, and End
/// session. When [live] is false, a Start session button instead.
class LeadPanel extends StatelessWidget {
  const LeadPanel({
    required this.code,
    required this.live,
    required this.onStart,
    required this.onEnd,
    this.followers = const [],
    this.page,
    super.key,
  });

  /// Devices following, and the page shown (1-based).
  final List<String> followers;
  final int? page;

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
              style: EncoreText.sans(size: 13, color: EncoreColors.white(0.6)),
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
            color: EncoreColors.white(0.05),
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
                    style: EncoreText.label(color: EncoreColors.white(0.45)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    code,
                    style: EncoreText.sans(
                      size: 44,
                      weight: FontWeight.w700,
                      letterSpacing: 6,
                      color: EncoreColors.amber,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.ensembleSessionCodeHint,
                    style: EncoreText.sans(
                      size: 12,
                      color: EncoreColors.white(0.5),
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
            for (final name in followers)
              SettingsRow(
                icon: TablerIcons.device_tablet,
                label: name,
                value: page == null ? null : l10n.ensembleFollowerPage(page!),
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
