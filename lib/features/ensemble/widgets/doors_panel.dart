import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Not in a session: what will this device do? Lead from this score,
/// join someone, or be the remote. Each opens its own screen.
class DoorsPanel extends StatelessWidget {
  const DoorsPanel({
    required this.onLead,
    required this.onJoin,
    required this.onRemote,
    super.key,
  });

  final VoidCallback onLead;
  final VoidCallback onJoin;
  final VoidCallback onRemote;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Text(
            l10n.ensembleIntro,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
        _Door(
          icon: TablerIcons.broadcast,
          title: l10n.ensembleLeadDoor,
          hint: l10n.ensembleLeadDoorHint,
          onTap: onLead,
        ),
        _Door(
          icon: TablerIcons.users,
          title: l10n.ensembleJoinDoor,
          hint: l10n.ensembleJoinDoorHint,
          onTap: onJoin,
        ),
        _Door(
          icon: TablerIcons.device_remote,
          title: l10n.ensembleRemoteDoor,
          hint: l10n.ensembleRemoteDoorHint,
          onTap: onRemote,
        ),
      ],
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Tap(
      onTap: onTap,
      radius: 16,
      color: EncoreColors.fill,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: EncoreColors.amber.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: AppIcon(icon, size: 22, color: EncoreColors.amber),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: EncoreText.sans(
                      size: TextSize.subhead,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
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
            const SizedBox(width: 8),
            AppIcon(
              TablerIcons.chevron_right,
              size: 16,
              color: EncoreColors.textMuted,
            ),
          ],
        ),
      ),
    ),
  );
}
