import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/score.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../ensemble_session.dart';
import '../shared/shared_scores.dart';

/// Over the score, what a player must know or decide about the leader's
/// scores, one thing at a time:
///
/// - a session that shared some is over: keep them, or they were removed;
/// - the score open here is another version than the leader's;
/// - the leader's scores don't fit on this tablet.
///
/// The reader leaves it out while performing: it waits until after.
class SharedNotices extends StatefulWidget {
  const SharedNotices({
    required this.score,
    this.session,
    this.onToast,
    super.key,
  });

  /// The score open in the reader.
  final Score score;

  /// The session to show (tests); the app's own otherwise.
  final Ensemble? session;
  final ValueChanged<String>? onToast;

  @override
  State<SharedNotices> createState() => _SharedNoticesState();
}

class _SharedNoticesState extends State<SharedNotices> {
  Ensemble get _e => widget.session ?? Ensemble.shared;
  bool _keeping = false;

  /// Closed for now: the score of a different version, or the space notice.
  int? _closedFor;
  bool _closedSpace = false;

  Future<void> _keep(SharedSession s) async {
    final failed = context.l10n.ensembleKeepFailed;
    setState(() => _keeping = true);
    try {
      await _e.store.keepAll(s);
    } on Object catch (e) {
      debugPrint('Could not keep the shared scores: $e');
      widget.onToast?.call(failed);
    } finally {
      if (mounted) setState(() => _keeping = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_e, _e.store]),
    builder: (context, _) => _notice(context.l10n) ?? const SizedBox.shrink(),
  );

  Widget? _notice(AppLocalizations l10n) {
    if (_e.store.pending case final s?) return _ended(l10n, s);
    if (_e.role != EnsembleRole.follow) return null;
    if (!_e.noSpace) _closedSpace = false;
    if (_e.noSpace && !_closedSpace) {
      return _NoticeCard(
        title: l10n.ensembleNoSpaceTitle,
        body: l10n.ensembleNoSpaceBody,
        onClose: () => setState(() => _closedSpace = true),
      );
    }
    final s = widget.score;
    if (_closedFor == s.id ||
        !_e.isLeaderScore(s) ||
        _e.matchOf(s) != PageMatch.different) {
      return null;
    }
    return _NoticeCard(
      title: l10n.ensembleDifferentTitle,
      body: l10n.ensembleDifferentBody,
      onClose: () => setState(() => _closedFor = s.id),
      actions: [
        if (_e.canReadLeaders)
          AmberButton(
            label: l10n.ensembleReadLeaders,
            height: 40,
            radius: 12,
            onTap: _e.readLeaders,
          ),
        SoftButton(
          label: l10n.ensembleFollowAnyway,
          height: 40,
          radius: 12,
          onTap: () => _e.followAnyway(s),
        ),
      ],
    );
  }

  Widget _ended(AppLocalizations l10n, SharedSession s) {
    final title = s.left
        ? l10n.ensembleYouLeft(s.leader)
        : l10n.ensembleLeaderEnded(s.leader);
    if (!s.keep) {
      return _NoticeCard(
        title: title,
        body: [
          l10n.ensembleScoresRemoved(s.removed),
          if (s.ownKept) l10n.ensembleMarkingsKept(s.leader),
        ].join(' '),
        actions: [
          SoftButton(
            label: l10n.ensembleOk,
            height: 40,
            radius: 12,
            onTap: () => _e.store.acknowledge(s),
          ),
        ],
      );
    }
    final n = s.entries.length;
    return _NoticeCard(
      title: title,
      body: l10n.ensembleKeepQuestion(n),
      actions: [
        if (_keeping)
          const SizedBox.square(
            dimension: 40,
            child: Padding(
              padding: EdgeInsets.all(8),
              child: CircularProgressIndicator(color: EncoreColors.amber),
            ),
          )
        else ...[
          AmberButton(
            label: l10n.ensembleKeep(n),
            height: 40,
            radius: 12,
            onTap: () => unawaited(_keep(s)),
          ),
          SoftButton(
            label: l10n.ensembleRemoveShared,
            height: 40,
            radius: 12,
            onTap: () => _e.store.removeAll(s),
          ),
        ],
      ],
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.title,
    required this.body,
    this.actions = const [],
    this.onClose,
  });

  final String title;
  final String body;
  final List<Widget> actions;

  /// Closes it with nothing decided.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: FrostedPanel(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: EncoreText.sans(
                      size: TextSize.subhead,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                if (onClose case final close?)
                  Semantics(
                    button: true,
                    label: context.l10n.commonClose,
                    child: Tap(
                      onTap: close,
                      radius: 12,
                      child: const SizedBox.square(
                        dimension: 32,
                        child: Center(child: AppIcon(TablerIcons.x, size: 14)),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              body,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textSecondary,
              ),
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          ],
        ),
      ),
    ),
  );
}
