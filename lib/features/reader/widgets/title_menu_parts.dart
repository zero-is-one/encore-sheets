import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../browse/filters/filter_header_controls.dart';
import '../browse/list_popover_panel.dart';

/// The two views of the title menu in a setlist, in the place of its
/// heading: Setlist and Score, the open one underlined (violet for the
/// setlist, white for the score). Their names are in the top bar, right
/// above.
class TitleMenuTabs extends StatelessWidget {
  const TitleMenuTabs({
    required this.onScore,
    required this.onChange,
    super.key,
  });

  /// The score is the view showing.
  final bool onScore;

  /// Shows the score (true) or the setlist.
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      _Tab(
        label: context.l10n.notesTabSetlist,
        line: EncoreColors.setlist,
        open: !onScore,
        onTap: () => onChange(false),
      ),
      _Tab(
        label: context.l10n.notesTabScore,
        line: EncoreColors.here,
        open: onScore,
        onTap: () => onChange(true),
      ),
    ],
  );
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.line,
    required this.open,
    required this.onTap,
  });

  final String label;
  final Color line;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Flexible(
    child: Tap(
      onTap: onTap,
      radius: 8,
      selected: open,
      child: Container(
        height: HeaderIconButton.size,
        constraints: const BoxConstraints(minWidth: 56),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: open ? line : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: open ? FontWeight.w600 : FontWeight.w500,
              color: open
                  ? EncoreColors.textPrimary
                  : EncoreColors.textTertiary,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The title menu showing a score: [heading] (its name, or the
/// [TitleMenuTabs]) with Share at its end, over [child]. Its heading is
/// where the setlist's is, so switching between them moves nothing.
class TitleMenuScorePanel extends StatelessWidget {
  const TitleMenuScorePanel({
    required this.width,
    required this.heading,
    required this.onShare,
    required this.child,
    super.key,
  });

  /// The heading's height, with the space around it.
  static const headingHeight = 20 + HeaderIconButton.size + 12;

  final double width;
  final Widget heading;
  final VoidCallback? onShare;
  final Widget child;

  @override
  Widget build(BuildContext context) => FrostedPanel(
    width: width,
    padding: EdgeInsets.zero,
    borderColor: EncoreColors.amber.withValues(alpha: 0.45),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ListPopoverPanel.pad,
            20,
            ListPopoverPanel.pad,
            12,
          ),
          child: SizedBox(
            height: HeaderIconButton.size,
            child: Row(
              children: [
                Expanded(child: heading),
                if (onShare case final share?) ...[
                  const SizedBox(width: 8),
                  HeaderIconButton(
                    icon: TablerIcons.share,
                    tooltip: context.l10n.setlistMenuShare,
                    onTap: share,
                  ),
                ],
              ],
            ),
          ),
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: child,
          ),
        ),
      ],
    ),
  );
}

/// The heading of a score read on its own: its [title], then [detail].
class TitleMenuScoreName extends StatelessWidget {
  const TitleMenuScoreName({
    required this.title,
    required this.detail,
    super.key,
  });

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: title,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        TextSpan(
          text: '  $detail',
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
      ],
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}
