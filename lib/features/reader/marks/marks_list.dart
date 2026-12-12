import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'panel_parts.dart';
import 'score_marks.dart';

/// One line of the list: a link's start, a link's landing, or a button,
/// on [page] at height [y] (a page fraction).
typedef _Entry = ({
  int page,
  double y,
  JumpLink? link,
  bool landing,
  PageButton? button,
});

/// Everything in the score, one list grouped by page: where each link
/// starts and lands, and each button. The page showing is marked. Tap a
/// line to turn to it and open its settings.
class MarksList extends StatelessWidget {
  const MarksList({
    required this.editor,
    required this.page,
    required this.onGoTo,
    super.key,
  });

  final ActionButtonsEditor editor;

  /// 0-based page showing.
  final int page;
  final ValueChanged<int> onGoTo;

  List<_Entry> get _entries {
    final m = editor.marks;
    return [
      for (final l in m.links) ...[
        (page: l.from, y: l.at.dy, link: l, landing: false, button: null),
        (page: l.to, y: l.landing.dy, link: l, landing: true, button: null),
      ],
      for (final b in m.buttons)
        (page: b.page, y: b.at.dy, link: null, landing: false, button: b),
    ]..sort((a, b) => a.page != b.page ? a.page - b.page : a.y.compareTo(b.y));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entries = _entries;
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          l10n.marksNothingYet,
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textTertiary,
          ),
        ),
      );
    }
    final rows = <Widget>[];
    int? last;
    for (final e in entries) {
      if (e.page != last) {
        last = e.page;
        rows.add(
          PanelLabel(
            e.page == page
                ? l10n.marksPageShowing(e.page + 1)
                : l10n.marksOnPage(e.page + 1),
          ),
        );
      }
      rows.add(_row(l10n, e));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _row(AppLocalizations l10n, _Entry e) {
    final links = editor.marks.links;
    final Widget lead;
    final String text;
    String? trail;
    if (e.link case final l?) {
      final n = links.indexOf(l) + 1;
      lead = _number(n, l.color, landing: e.landing);
      text = e.landing ? l10n.marksLinkLandsHere(l.label) : l.label;
      if (!e.landing) trail = l10n.marksLinkTo(l.to + 1);
    } else {
      final b = e.button!;
      lead = Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: b.color,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Center(
          child: AppIcon(b.action.icon, size: 12, color: EncoreColors.ink),
        ),
      );
      text = b.label.isEmpty ? b.action.label(l10n) : b.label;
      if (b.label.isNotEmpty) trail = b.action.label(l10n);
    }
    return Tap(
      onTap: () {
        onGoTo(e.page);
        if (e.link case final l?) {
          editor.selectLink(l);
        } else {
          editor.selectButton(e.button);
        }
      },
      radius: 10,
      color: e.page == page ? EncoreColors.fill : Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            lead,
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: e.landing ? EncoreColors.textSecondary : Colors.white,
                ),
              ),
            ),
            if (trail case final t?)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: Text(
                  t,
                  maxLines: 1,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static Widget _number(int n, Color c, {required bool landing}) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: landing ? Colors.transparent : c.withValues(alpha: 0.5),
      shape: BoxShape.circle,
      border: Border.all(color: c, width: 1.5),
    ),
    child: Center(
      child: Text(
        '$n',
        style: EncoreText.sans(
          size: TextSize.caption,
          weight: FontWeight.w700,
          color: landing ? c : Colors.white,
        ),
      ),
    ),
  );
}
