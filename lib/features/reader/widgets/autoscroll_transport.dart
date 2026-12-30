import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'autoscroll_button.dart';
import 'display_rows.dart';

/// How far through a page's time a timed turn is (0–1), and whole seconds
/// left before it.
typedef TurnCountdown = ({double progress, int left});

/// The play card opened from the button beside the seek bar, in two parts.
///
/// Auto-turn (or Auto-scroll): play or pause beside the speed, then "Slower"
/// and "Faster" on a row of their own, half each, so the words fit in every
/// language. They are words because a − and + beside a number of seconds
/// read backwards (+ made the number smaller). While timing pages a ring
/// around play and a line under the speed count down to the next turn, with
/// "+5 s" for this page beside them; in a setlist, "Continue into next
/// piece". When it turns pages ([paged]) the speed is seconds a page; when
/// it scrolls, seconds a screen.
///
/// Perform: "Lock the page" ([onLock]) turns on performance mode.
///
/// On a phone held sideways the two parts are side by side. Without room
/// for all of it, it scrolls.
///
/// It has no close button of its own: the button that opens it turns into
/// an X while it's open, and tapping the page closes it too.
class AutoscrollTransport extends StatelessWidget {
  const AutoscrollTransport({
    required this.paged,
    required this.running,
    required this.seconds,
    required this.countdown,
    required this.next,
    required this.onPlay,
    required this.onSlower,
    required this.onFaster,
    required this.onAddTime,
    required this.onLock,
    this.onNext,
    this.move,
    this.onMove,
    super.key,
  });

  final bool paged;
  final bool running;

  /// Seconds a page ([paged]) or a screen.
  final int seconds;
  final ValueListenable<TurnCountdown> countdown;

  /// Carries on into the next setlist piece at the end.
  final bool next;

  /// Starts or stops auto-advance.
  final VoidCallback onPlay;
  final VoidCallback onSlower;
  final VoidCallback onFaster;

  /// "+5 s" on this page.
  final VoidCallback onAddTime;

  /// Locks the page (performance mode).
  final VoidCallback onLock;

  /// Flips [next]; null outside a setlist, which hides the row.
  final VoidCallback? onNext;

  /// Scroll and Reflow: how far each move goes ("Each move"), and a call
  /// to change it. Null hides the row (pages turning).
  final ScrollMove? move;
  final ValueChanged<ScrollMove>? onMove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final timed = paged && running;
    final play = RoundIconButton(
      icon: running ? TablerIcons.player_pause : TablerIcons.player_play,
      tooltip: running
          ? (paged ? l10n.autoscrollStopTurning : l10n.autoscrollStopScrolling)
          : (paged
                ? l10n.autoscrollStartTurning
                : l10n.autoscrollStartScrolling),
      onTap: onPlay,
      size: timed ? 36 : 44,
      iconSize: 14,
      background: EncoreColors.amber,
      foreground: EncoreColors.ink,
    );
    final heading = EncoreText.label(color: EncoreColors.textTertiary);
    final speed = [
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Text(
          paged ? l10n.autoscrollHeadingTurn : l10n.autoscrollHeadingScroll,
          style: heading,
        ),
      ),
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: Row(
          children: [
            if (timed)
              ValueListenableBuilder(
                valueListenable: countdown,
                builder: (context, c, child) => Semantics(
                  label: l10n.autoscrollCountdown(c.left),
                  child: CustomPaint(
                    painter: CountdownRingPainter(c.progress),
                    child: SizedBox.square(
                      dimension: 44,
                      child: Center(child: child),
                    ),
                  ),
                ),
                child: play,
              )
            else
              play,
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    paged
                        ? l10n.autoscrollPerPage(seconds)
                        : l10n.autoscrollPerScreen(seconds),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.subhead,
                      weight: FontWeight.w500,
                    ),
                  ),
                  // The ring around play already says this aloud.
                  if (timed)
                    ExcludeSemantics(
                      child: ValueListenableBuilder(
                        valueListenable: countdown,
                        builder: (context, c, _) => Text(
                          l10n.autoscrollNextPageIn(c.left),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(
                            size: TextSize.caption,
                            color: EncoreColors.textTertiary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Beside the countdown, away from the speed: this "+" adds
            // time.
            if (timed) ...[
              const SizedBox(width: 8),
              _PillButton(
                icon: TablerIcons.clock_plus,
                label: l10n.autoscrollAddFive,
                tooltip: l10n.autoscrollAddTime,
                onTap: onAddTime,
              ),
            ],
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(0, 10, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: _PillButton(
                icon: TablerIcons.chevron_left,
                label: l10n.autoscrollSlower,
                onTap: onSlower,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PillButton(
                icon: TablerIcons.chevrons_right,
                label: l10n.autoscrollFaster,
                onTap: onFaster,
                iconAfter: true,
              ),
            ),
          ],
        ),
      ),
      if ((move, onMove) case (final move?, final pick?)) ...[
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          child: Text(l10n.autoscrollEachMove, style: heading),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: DisplaySegments(
            labels: [for (final m in ScrollMove.values) m.label(l10n)],
            flex: [
              for (final m in ScrollMove.values) m.fraction == null ? 2 : 1,
            ],
            selected: move.index,
            onSelect: (i) => pick(ScrollMove.values[i]),
          ),
        ),
      ],
    ];
    final goesOn = [
      if (onNext case final tap?)
        Tap(
          onTap: tap,
          radius: 10,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(0, 10, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.autoscrollContinueNext,
                    style: EncoreText.sans(size: TextSize.body),
                  ),
                ),
                EncoreSwitch(value: next, onTap: tap),
              ],
            ),
          ),
        ),
    ];
    final perform = [
      Text(l10n.autoscrollHeadingPerform, style: heading),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: _LockButton(onTap: onLock),
      ),
    ];
    Widget column(List<Widget> children) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    final sideways = PhoneScreen.sideways(context);
    return Container(
      width: sideways ? 580 : 320,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: EncoreColors.border),
      ),
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 14),
        child: sideways
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: column(speed)),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 8,
                        end: 16,
                      ),
                      child: VerticalDivider(
                        width: 1,
                        color: EncoreColors.divider,
                      ),
                    ),
                    Expanded(
                      child: column([
                        ...goesOn,
                        SizedBox(height: goesOn.isEmpty ? 6 : 14),
                        ...perform,
                      ]),
                    ),
                  ],
                ),
              )
            : column([
                ...speed,
                ...goesOn,
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(0, 14, 8, 10),
                  child: Divider(height: 1, color: EncoreColors.divider),
                ),
                ...perform,
              ]),
      ),
    );
  }
}

/// A round-ended button with an icon and a word: "Slower", "Faster",
/// "+5 s". [iconAfter] puts the icon after the word.
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tooltip,
    this.iconAfter = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// A longer name, for when [label] is short ("+5 s"). Without one,
  /// [label] names it, and it fills the width it's given, a long word
  /// ending in "…".
  final String? tooltip;
  final bool iconAfter;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(width: 6);
    final iconWidget = AppIcon(icon, size: 14);
    final fill = tooltip == null;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(size: TextSize.callout, weight: FontWeight.w500),
    );
    return Tap(
      onTap: onTap,
      tooltip: tooltip,
      semanticLabel: fill ? label : null,
      radius: 20,
      color: EncoreColors.fill,
      child: SizedBox(
        height: 40,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!iconAfter) ...[iconWidget, gap],
                if (fill) Flexible(child: text) else text,
                if (iconAfter) ...[gap, iconWidget],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Lock the page", with how to unlock underneath.
class _LockButton extends StatelessWidget {
  const _LockButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        radius: 12,
        color: EncoreColors.fill,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const AppIcon(TablerIcons.lock, size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.autoscrollLockTitle,
                      style: EncoreText.sans(size: TextSize.body),
                    ),
                    Text(
                      l10n.autoscrollLockBody,
                      style: EncoreText.sans(
                        size: TextSize.caption,
                        color: EncoreColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
