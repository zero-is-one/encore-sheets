import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/score_section.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../import/cloud/widgets/cloud_dialog.dart';
import '../engine/merge_asker.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';
import '../run/sync_peer.dart';
import '../run/sync_session.dart';
import 'merge_summary.dart';
import 'shores_view.dart';
import 'sync_texts.dart';

/// Asks the user during a sync, with dialogs: each merge question
/// ([MergeDialog]), which score is which, and warnings to confirm.
/// [onAsking] hears what's on screen (a device host tells the joining
/// device).
class DialogPrompter implements SyncPrompter {
  DialogPrompter(this.context, {required this.other, this.onAsking});

  final BuildContext context;

  /// The other side's name.
  final String other;
  final void Function(String? title)? onAsking;

  @override
  Future<MergeAnswer> ask(MergeQuestion q) async {
    onAsking?.call(q.title);
    try {
      while (true) {
        if (!context.mounted) throw const SyncCancelled();
        final a = await showCloudDialog<MergeAnswer>(
          context,
          maxWidth: 820,
          maxHeight: 640,
          child: MergeDialog(question: q, other: other),
        );
        if (a != null) return a;
        if (!context.mounted) throw const SyncCancelled();
        if (await confirmCancelSync(context)) throw const SyncCancelled();
      }
    } finally {
      onAsking?.call(null);
    }
  }

  @override
  Future<String?> whichScore(
    SideScore score,
    SyncSide side,
    List<SideScore> candidates,
  ) async {
    final l10n = context.l10n;
    onAsking?.call(score.title);
    try {
      return await showCloudDialog<String>(
        context,
        maxWidth: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CloudDialogTitle(l10n.syncWhichTitle),
            const SizedBox(height: 6),
            Text(
              l10n.syncWhichBody(score.title, l10n.sideName(side, other)),
              style: EncoreText.sans(size: 13, color: EncoreColors.white(0.7)),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final c in candidates)
                    ListTile(
                      title: Text(c.title, style: EncoreText.sans(size: 15)),
                      subtitle: Text(
                        l10n.syncMergePages(
                          ((c.sections[ScoreSection.document]?.data
                                      as Map?)?['pages']
                                  as int?) ??
                              0,
                        ),
                        style: EncoreText.sans(
                          size: 12,
                          color: EncoreColors.white(0.6),
                        ),
                      ),
                      onTap: () => Navigator.of(context).pop(c.uid),
                    ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.syncWhichNone),
              ),
            ),
          ],
        ),
      );
    } finally {
      onAsking?.call(null);
    }
  }

  @override
  Future<bool> confirm(SyncWarning w) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: EncoreColors.ink,
        title: Text(l10n.syncWarnTitle, style: EncoreText.serif(size: 22)),
        content: Text(
          l10n.warningText(w, other),
          style: EncoreText.sans(size: 14, color: EncoreColors.white(0.75)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              l10n.syncContinue,
              style: const TextStyle(color: EncoreColors.amber),
            ),
          ),
        ],
      ),
    );
    return ok ?? false;
  }
}

/// One difference: each side's version in a column, and which to keep.
class MergeDialog extends StatefulWidget {
  const MergeDialog({required this.question, required this.other, super.key});

  final MergeQuestion question;
  final String other;

  @override
  State<MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<MergeDialog> {
  bool _all = false;

  String _title(AppLocalizations l10n) {
    final q = widget.question;
    return switch (q.kind) {
      QuestionKind.section => l10n.syncMergeSectionTitle(
        q.title,
        l10n.sectionName(q.section ?? ScoreSection.details).toLowerCase(),
      ),
      QuestionKind.group || QuestionKind.groupOnlyOne =>
        q.groupKind == GroupKind.library
            ? l10n.syncMergeLibraryTitle(q.title)
            : l10n.syncMergeSetlistTitle(q.title),
      _ => q.title,
    };
  }

  void _pick(SyncSide? side) =>
      Navigator.of(context).pop<MergeAnswer>((pick: side, forAll: _all));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final q = widget.question;
    Widget column(SyncSide side) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: EncoreColors.row,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: EncoreColors.white(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.sideName(side, widget.other),
              style: EncoreText.sans(size: 15, weight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  mergeSummary(l10n, q, side).join('\n'),
                  style: EncoreText.sans(
                    size: 13,
                    height: 1.5,
                    color: EncoreColors.white(0.8),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.syncMergeEyebrow,
          style: EncoreText.label(color: EncoreColors.amber),
        ),
        const SizedBox(height: 4),
        CloudDialogTitle(_title(l10n)),
        const SizedBox(height: 12),
        Expanded(
          // Side by side, or one above the other on narrow screens.
          child: LayoutBuilder(
            builder: (context, c) => Flex(
              direction: c.maxWidth < 560 ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                column(SyncSide.here),
                const SizedBox(width: 12, height: 10),
                column(SyncSide.there),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.syncMergeNote,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
        ),
        CheckboxListTile(
          value: _all,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: EncoreColors.amber,
          title: Text(l10n.syncMergeApplyAll, style: EncoreText.sans(size: 14)),
          onChanged: (v) => setState(() => _all = v ?? false),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            SoftButton(
              label: l10n.syncMergeUseThis,
              height: 48,
              onTap: () => _pick(SyncSide.here),
            ),
            SoftButton(
              label: l10n.syncMergeSkip,
              height: 48,
              onTap: () => _pick(null),
            ),
            AmberButton(
              label: l10n.syncMergeUseOther(widget.other),
              height: 48,
              onTap: () => _pick(SyncSide.there),
            ),
          ],
        ),
      ],
    );
  }
}
