import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/pages/settings_controls.dart';
import '../ai_models.dart';
import '../ai_store.dart';

/// Setlists assistants proposed, waiting for Approve (which creates the
/// setlist) or Discard. Nothing when none are waiting.
class ProposalsSection extends StatelessWidget {
  const ProposalsSection({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AiStore.shared,
    builder: (context, _) => _body(context),
  );

  Widget _body(BuildContext context) {
    final pending = AiStore.shared.pending;
    if (pending.isEmpty) return const SizedBox.shrink();
    return SettingsBlock(
      title: context.l10n.aiProposalsTitle,
      child: Column(
        children: [
          for (final p in pending.reversed) ...[
            _ProposalCard(p),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard(this.p);

  final SetlistProposal p;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55));
    final scores = [for (final id in p.scoreIds) ?Library.shared.tryById(id)];
    final pages = scores.fold(0, (sum, s) => sum + s.pages);
    // A total time only when every piece has a duration set by hand.
    final timed = scores.isNotEmpty && scores.every((s) => s.seconds != null);
    final seconds = scores.fold(0, (sum, s) => sum + (s.seconds ?? 0));
    final monthAgo = DateTime.now().subtract(const Duration(days: 30));
    final rusty = scores
        .where((s) => s.openedAt?.isBefore(monthAgo) ?? true)
        .length;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIcon(
                TablerIcons.playlist,
                size: 16,
                color: EncoreColors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  p.name,
                  style: EncoreText.sans(size: 15, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              l10n.aiProposalFrom(p.assistant),
              l10n.aiPieceCount(scores.length),
              l10n.commonPageCount(pages),
              if (timed) l10n.aiProposalMinutes((seconds / 60).round()),
            ].join(' · '),
            style: muted,
          ),
          if (rusty > 0) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const AppIcon(
                  TablerIcons.clock_exclamation,
                  size: 14,
                  color: EncoreColors.amber,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.aiProposalNotOpenedLately(rusty),
                    style: muted.copyWith(color: EncoreColors.amber),
                  ),
                ),
              ],
            ),
          ],
          if (p.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(p.note, style: muted.copyWith(height: 1.4)),
          ],
          const SizedBox(height: 8),
          for (final (i, s) in scores.take(8).indexed)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                s.composer.isEmpty
                    ? l10n.aiProposalItem(i + 1, s.title)
                    : l10n.aiProposalItemWithComposer(
                        i + 1,
                        s.title,
                        s.composer,
                      ),
                style: EncoreText.sans(size: 13),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (scores.length > 8)
            Text(l10n.aiProposalMore(scores.length - 8), style: muted),
          const SizedBox(height: 12),
          Row(
            children: [
              AmberButton(
                label: l10n.aiApprove,
                icon: TablerIcons.check,
                height: 38,
                radius: 10,
                fontSize: 13,
                onTap: () {
                  final made = AiStore.shared.approve(p);
                  showAppToast(context, l10n.aiSetlistCreated(made.name));
                },
              ),
              const SizedBox(width: 10),
              SoftButton(
                label: l10n.aiDiscard,
                icon: TablerIcons.x,
                height: 38,
                radius: 10,
                fontSize: 13,
                onTap: () => AiStore.shared.discard(p),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
