import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';
import '../widgets/logbook_page.dart';
import '../widgets/logbook_parts.dart';
import 'goal_editor.dart';
import 'goal_ring.dart';
import 'share_progress_card.dart';

/// One goal opened from the Goals list: a timeline of its results over the
/// past ninety days (newest on the right; tap one to share it), then the
/// form that edits it.
class GoalDetail extends StatefulWidget {
  const GoalDetail({
    required this.goal,
    required this.logs,
    required this.onChanged,
    required this.onDelete,
    required this.onBack,
    super.key,
  });

  final Goal goal;
  final List<DayLog> logs;
  final ValueChanged<Goal> onChanged;
  final VoidCallback onDelete;
  final VoidCallback onBack;

  @override
  State<GoalDetail> createState() => _GoalDetailState();
}

class _GoalDetailState extends State<GoalDetail> {
  /// The result being shared, if any.
  GoalResult? _sharing;

  void _share(GoalResult r) {
    if (!LogbookScroll.isShared(context)) return setState(() => _sharing = r);
    // The page is taller than the screen there: over all of it instead.
    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (context) => ShareProgressCard(
        goal: widget.goal,
        result: r,
        onClose: () => Navigator.of(context).pop(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final goal = widget.goal;
    final history = goalHistory(goal, widget.logs);
    return Stack(
      children: [
        LogbookPage(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          children: [
            LogbookSubHeader(
              back: l10n.logbookTabGoals,
              title: goal.title(l10n),
              onBack: widget.onBack,
              trailing: [
                SoftButton(
                  icon: TablerIcons.trash,
                  height: 36,
                  radius: 10,
                  horizontal: 12,
                  onTap: widget.onDelete,
                ),
              ],
            ),
            const SizedBox(height: 16),
            LogbookPanel(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      l10n.logbookGoalResults,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _timeline(l10n, history),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GoalEditor(goal: goal, onChanged: widget.onChanged),
          ],
        ),
        if (_sharing case final r?)
          Positioned.fill(
            child: ShareProgressCard(
              goal: goal,
              result: r,
              onClose: () => setState(() => _sharing = null),
            ),
          ),
      ],
    );
  }

  Widget _timeline(AppLocalizations l10n, List<GoalResult> history) {
    final goal = widget.goal;
    final small = goal.term == GoalTerm.day;
    // A time axis: newest on the right in every language.
    return SizedBox(
      height: small ? 74 : 92,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: _timelineList(l10n, goal, history, small: small),
      ),
    );
  }

  Widget _timelineList(
    AppLocalizations l10n,
    Goal goal,
    List<GoalResult> history, {
    required bool small,
  }) => ListView.separated(
    scrollDirection: Axis.horizontal,
    reverse: true,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    itemCount: history.length,
    separatorBuilder: (_, _) => SizedBox(width: small ? 4 : 10),
    itemBuilder: (context, i) {
      final r = history[history.length - 1 - i];
      final f = goalFraction(goal, r.amount);
      final label = switch (goal.term) {
        GoalTerm.day => DateFormat.d(l10n.localeName).format(r.start),
        GoalTerm.week => formatShortDay(l10n, r.start),
        GoalTerm.month => formatShortMonth(l10n, r.start),
        GoalTerm.allTime => l10n.logbookSoFar,
      };
      return SizedBox(
        width: small ? 34 : 60,
        child: Tap(
          onTap: () => _share(r),
          radius: 10,
          color: i == 0 ? EncoreColors.fill : Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GoalRing(fraction: f, size: small ? 24 : 40),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: i == 0
                      ? EncoreColors.textPrimary
                      : EncoreColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
