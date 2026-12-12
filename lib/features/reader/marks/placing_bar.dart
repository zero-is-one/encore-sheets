import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';
import 'page_strip.dart';
import 'score_marks.dart';

/// The Links & Buttons panel folded into a bar while a tap on the page
/// places something, so the page stays clear. For a link it names both
/// taps up front (where it starts, then where it lands) and lights the
/// one to do; while choosing the landing, a strip of the score's pages
/// (with [thumb]) picks the page instead of turning one by one. For a
/// button it says what to tap and turns pages. Cancel either way. The
/// panel comes back once it's placed.
class PlacingBar extends StatelessWidget {
  const PlacingBar({
    required this.editor,
    required this.page,
    required this.pageCount,
    required this.onStep,
    this.thumb,
    this.onPickPage,
    super.key,
  });

  final ActionButtonsEditor editor;

  /// 0-based page showing, and how many pages the score has.
  final int page;
  final int pageCount;
  final ValueChanged<int> onStep;

  /// Draws a page small, for the strip; without it the bar turns pages.
  final PageThumbOf? thumb;

  /// A page picked in the strip.
  final ValueChanged<int>? onPickPage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final e = editor;
    final link = e.placing != Placing.button;
    final landing = e.placing == Placing.linkLanding;
    final strip = landing && thumb != null;
    final bar = FrostedPanel(
      radius: 28,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 6, 6),
      borderColor: EncoreColors.amber.withValues(alpha: 0.55),
      child: Row(
        children: [
          Expanded(
            child: link
                ? Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _Step(
                        n: 1,
                        label: l10n.marksStepStart,
                        state: landing ? _State.done : _State.now,
                      ),
                      _Step(
                        n: 2,
                        label: e.landsAtStart
                            ? l10n.marksStepLandsAtStart
                            : l10n.marksStepLanding,
                        state: e.landsAtStart
                            ? _State.done
                            : landing
                            ? _State.now
                            : _State.later,
                      ),
                    ],
                  )
                : Text(
                    l10n.marksPlaceButton(e.arming?.label(l10n) ?? ''),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.amber,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          if (!strip) ...[_pager(l10n), const SizedBox(width: 8)],
          SoftButton(
            label: l10n.commonCancel,
            height: 44,
            radius: 22,
            fontSize: 13,
            onTap: () => e.update(e.cancelPlacing),
          ),
        ],
      ),
    );
    if (!strip) return bar;
    final start = e.linkStart;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        bar,
        const SizedBox(height: 8),
        FrostedPanel(
          radius: 16,
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
          child: PageStrip(
            count: pageCount,
            // Turning the reader: the page showing; side by side: the one
            // offered on the right.
            selected: onPickPage != null ? page : e.landingPage,
            start: start?.page ?? -1,
            color: e.target?.color ?? nextLinkColor(e.marks.links.length),
            thumb: thumb!,
            onPick: (p) {
              e.showLanding(p);
              onPickPage?.call(p);
            },
          ),
        ),
      ],
    );
  }

  /// Pages run left to right in every language: never mirrored.
  Widget _pager(AppLocalizations l10n) => Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RoundIconButton(
          icon: TablerIcons.chevron_left,
          tooltip: l10n.settingsActionPrevious,
          size: 44,
          iconSize: 14,
          background: EncoreColors.fillRaised,
          onTap: page > 0 ? () => onStep(-1) : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            l10n.readerPagerLabel(page + 1, pageCount),
            style: EncoreText.sans(size: TextSize.footnote),
          ),
        ),
        RoundIconButton(
          icon: TablerIcons.chevron_right,
          tooltip: l10n.settingsActionNext,
          size: 44,
          iconSize: 14,
          background: EncoreColors.fillRaised,
          onTap: page < pageCount - 1 ? () => onStep(1) : null,
        ),
      ],
    ),
  );
}

enum _State { done, now, later }

/// One numbered tap in the bar: done (a tick, green), the one to do now
/// (amber), or still to come (dim).
class _Step extends StatelessWidget {
  const _Step({required this.n, required this.label, required this.state});

  final int n;
  final String label;
  final _State state;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      _State.done => EncoreColors.emerald,
      _State.now => EncoreColors.amber,
      _State.later => EncoreColors.textMuted,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.5),
          ),
          child: Center(
            child: state == _State.done
                ? AppIcon(TablerIcons.check, size: 11, color: color)
                : Text(
                    '$n',
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      weight: FontWeight.w700,
                      color: color,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: state == _State.now ? FontWeight.w600 : FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
