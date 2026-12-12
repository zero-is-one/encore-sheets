import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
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
/// Auto-turn (or Auto-scroll): play or pause, slower, the speed, faster,
/// and "+5 s" while timing pages, with a ring around play counting down to
/// the next turn; in a setlist, "Continue into next piece". When it turns
/// pages ([paged]) the speed is seconds a page; when it scrolls, seconds a
/// screen.
///
/// Perform: "Lock the page" ([onLock]) turns on performance mode.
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

  /// Scroll view: how far each move goes ("Each move"), and a call to
  /// change it. Null hides the row (pages turning, Reflow).
  final ScrollMove? move;
  final ValueChanged<ScrollMove>? onMove;

  @override
  Widget build(BuildContext context) {
    Widget button(
      IconData icon,
      String tip,
      VoidCallback onTap, {
      bool on = false,
      double size = 40,
    }) => RoundIconButton(
      tooltip: tip,
      icon: icon,
      size: size,
      iconSize: 14,
      background: on ? EncoreColors.amber : EncoreColors.fill,
      foreground: on ? EncoreColors.ink : Colors.white,
      onTap: onTap,
    );
    final l10n = context.l10n;
    final timed = paged && running;
    final play = button(
      running ? TablerIcons.player_pause : TablerIcons.player_play,
      running
          ? (paged ? l10n.autoscrollStopTurning : l10n.autoscrollStopScrolling)
          : (paged
                ? l10n.autoscrollStartTurning
                : l10n.autoscrollStartScrolling),
      onPlay,
      on: true,
      size: timed ? 36 : 44,
    );
    final heading = EncoreText.label(color: EncoreColors.textTertiary);
    return Container(
      width: 320,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 14),
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: EncoreColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                button(TablerIcons.minus, l10n.autoscrollSlower, onSlower),
                Expanded(
                  child: Text(
                    paged
                        ? l10n.autoscrollSecondsPerPage(seconds)
                        : l10n.autoscrollSecondsPerScreen(seconds),
                    textAlign: TextAlign.center,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
                button(TablerIcons.plus, l10n.autoscrollFaster, onFaster),
                if (timed) ...[
                  const SizedBox(width: 6),
                  button(
                    TablerIcons.clock_plus,
                    l10n.autoscrollAddTime,
                    onAddTime,
                  ),
                ],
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
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(0, 14, 8, 10),
            child: Divider(height: 1, color: EncoreColors.divider),
          ),
          Text(l10n.autoscrollHeadingPerform, style: heading),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: _LockButton(onTap: onLock),
          ),
        ],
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
