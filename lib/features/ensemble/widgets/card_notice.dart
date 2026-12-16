import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Something in the Ensemble card needs the player: what went wrong
/// ([title]), what to do about it ([body]), and a button for it if there
/// is one ([action]).
class CardNotice extends StatelessWidget {
  const CardNotice({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EncoreColors.rose.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.rose.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(icon, size: 16, color: EncoreColors.rose),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textSecondary,
            ),
          ),
          if (action case final a?) ...[const SizedBox(height: 10), a],
        ],
      ),
    ),
  );
}

/// Joining didn't work: nobody answered the code (guest Wi-Fi often keeps
/// devices apart), or the two versions of the app can't play together
/// ([update]).
class JoinFailedNotice extends StatelessWidget {
  const JoinFailedNotice({this.update = false, super.key});

  final bool update;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CardNotice(
      icon: update ? TablerIcons.refresh_alert : TablerIcons.wifi_off,
      title: update ? l10n.ensembleUpdateTitle : l10n.ensembleJoinFailedTitle,
      body: update ? l10n.ensembleUpdateBody : l10n.ensembleJoinFailedHint,
    );
  }
}
