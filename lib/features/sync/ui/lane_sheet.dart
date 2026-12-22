import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../import/cloud/widgets/cloud_dialog.dart';
import '../engine/merge_asker.dart';
import '../model/sync_plan.dart';
import '../run/sync_session.dart';
import 'device_parts.dart';
import 'sync_texts.dart';

/// Everything in one lane: what crosses each way, searchable, each with a
/// switch to leave it out of this sync; and in the "Ask me" rules, the
/// differences still waiting for an answer, answered one by one or for the
/// whole lane.
Future<void> showLaneSheet(
  BuildContext context, {
  required SyncSession session,
  required Lane lane,
  required SyncSide side,
}) => showCloudDialog<void>(
  context,
  maxWidth: 640,
  maxHeight: 780,
  child: LaneSheet(session: session, lane: lane, side: side),
);

class LaneSheet extends StatefulWidget {
  const LaneSheet({
    required this.session,
    required this.lane,
    required this.side,
    super.key,
  });

  final SyncSession session;
  final Lane lane;
  final SyncSide side;

  @override
  State<LaneSheet> createState() => _LaneSheetState();
}

class _LaneSheetState extends State<LaneSheet> {
  late SyncSide _side = widget.side;
  String _query = '';

  SyncSession get _s => widget.session;
  String get _other => _s.peer.name;

  List<LaneItem> _items(SyncSide side) =>
      _s.full?.of(side).lanes[widget.lane] ?? const [];

  bool _isOut(SyncSide side, String uid) =>
      _s.leftOut.contains((side: side, lane: widget.lane, uid: uid));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _s,
    builder: (context, _) {
      final l10n = context.l10n;
      final q = _query.trim().toLowerCase();
      final items = [
        for (final i in _items(_side))
          if (q.isEmpty || i.title.toLowerCase().contains(q)) i,
      ];
      final asks = [
        for (final p in _s.pending)
          if (p.lane == widget.lane &&
              (q.isEmpty || p.title.toLowerCase().contains(q)))
            p,
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: CloudDialogTitle(l10n.laneName(widget.lane))),
              IconButton(
                tooltip: l10n.commonClose,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(TablerIcons.x),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Segments<SyncSide>(
                values: [SyncSide.here, if (!_s.peer.readOnly) SyncSide.there],
                value: _side,
                label: (s) =>
                    l10n.syncLaneTo(l10n.sideName(s, _other), _items(s).length),
                onChanged: (s) => setState(() => _side = s),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(TablerIcons.search, size: 18),
              hintText: l10n.syncLaneSearch,
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 10),
          Expanded(
            // One list, so the questions leave room in a short window.
            child: CustomScrollView(
              slivers: [
                if (asks.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _Questions(
                      session: _s,
                      lane: widget.lane,
                      asks: asks,
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.syncLaneShown(items.length),
                          style: EncoreText.sans(
                            size: TextSize.callout,
                            color: EncoreColors.textTertiary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: items.isEmpty
                            ? null
                            : () => unawaited(_setAll(items, out: false)),
                        child: Text(l10n.syncLaneIncludeAll),
                      ),
                      TextButton(
                        onPressed: items.isEmpty
                            ? null
                            : () => unawaited(_setAll(items, out: true)),
                        child: Text(l10n.syncLaneLeaveAllOut),
                      ),
                    ],
                  ),
                ),
                if (items.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          l10n.syncLaneNothing,
                          style: EncoreText.sans(
                            size: TextSize.body,
                            color: EncoreColors.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverFixedExtentList.builder(
                    itemCount: items.length,
                    itemExtent: 52,
                    itemBuilder: (context, i) {
                      final item = items[i];
                      final out = _isOut(_side, item.uid);
                      return Semantics(
                        toggled: !out,
                        label: item.title,
                        child: InkWell(
                          onTap: () => unawaited(_setAll([item], out: !out)),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EncoreText.sans(
                                    size: TextSize.subhead,
                                    color: out
                                        ? EncoreColors.textMuted
                                        : Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              EncoreSwitch(
                                value: !out,
                                onTap: () =>
                                    unawaited(_setAll([item], out: !out)),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Future<void> _setAll(List<LaneItem> items, {required bool out}) =>
      _s.setLeftOut([
        for (final i in items) (side: _side, lane: widget.lane, uid: i.uid),
      ], out: out);
}

/// The lane's differences waiting for an answer: one answer for all, or
/// one each.
class _Questions extends StatelessWidget {
  const _Questions({
    required this.session,
    required this.lane,
    required this.asks,
  });

  final SyncSession session;
  final Lane lane;
  final List<MergeQuestion> asks;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final other = session.peer.name;
    Widget choices(void Function(SyncSide?) pick) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (label, side) in [
          (l10n.syncMergeUseThis, SyncSide.here),
          (l10n.syncMergeSkip, null),
          (l10n.syncMergeUseOther(other), SyncSide.there),
        ])
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 40),
              foregroundColor: Colors.white,
              side: BorderSide(color: EncoreColors.fillStrong),
            ),
            onPressed: () => pick(side),
            child: Text(label, style: EncoreText.sans(size: TextSize.callout)),
          ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1A10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF4A3B16)),
      ),
      constraints: const BoxConstraints(maxHeight: 260),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.syncWaitingAnswers(asks.length),
            style: EncoreText.sans(
              size: TextSize.body,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.syncLaneAnswerAll,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          choices((s) => unawaited(session.answerLane(lane, s))),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final q in asks)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          q.title,
                          style: EncoreText.sans(size: TextSize.body),
                        ),
                        const SizedBox(height: 4),
                        choices((s) => unawaited(session.answer(q, s))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
