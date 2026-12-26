import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/score.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../ensemble_session.dart';
import 'card_notice.dart';

/// In the card while following: how many of the leader's scores are here,
/// or that they don't fit; and for a different version of the score, the
/// two ways on (also offered over the score itself, where they may have
/// been closed).
class SharingStatus extends StatelessWidget {
  const SharingStatus({required this.session, required this.score, super.key});

  final Ensemble session;

  /// The score open in the reader.
  final Score score;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final e = session;
    final (ready, total) = e.received;
    final different =
        e.isLeaderScore(score) && e.matchOf(score) == PageMatch.different;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (e.noSpace) ...[
          const SizedBox(height: 12),
          CardNotice(
            icon: TablerIcons.alert_triangle,
            title: l10n.ensembleNoSpaceTitle,
            body: l10n.ensembleNoSpaceBody,
          ),
        ] else if (total > 0) ...[
          const SizedBox(height: 12),
          Row(
            spacing: 8,
            children: [
              AppIcon(
                ready == total ? TablerIcons.check : TablerIcons.download,
                size: 14,
                color: ready == total
                    ? EncoreColors.emerald
                    : EncoreColors.waiting,
              ),
              Expanded(
                child: Text(
                  ready == total
                      ? l10n.ensembleAllScoresHere(total)
                      : l10n.ensembleScoresHere(ready, total),
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (different) ...[
          const SizedBox(height: 12),
          Text(
            '${l10n.ensembleDifferentTitle}. ${l10n.ensembleDifferentBody}',
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (e.canReadLeaders)
                SoftButton(
                  label: l10n.ensembleReadLeaders,
                  height: 40,
                  radius: 12,
                  onTap: e.readLeaders,
                ),
              SoftButton(
                label: l10n.ensembleFollowAnyway,
                height: 40,
                radius: 12,
                onTap: () => e.followAnyway(score),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
