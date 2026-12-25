import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/enter_key.dart';
import '../../core/l10n/l10n.dart';
import '../../core/own_route.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../face/face_turner.dart';
import '../midi/midi_hub.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/settings/double_press.dart';
import 'ensemble_peer.dart';
import 'ensemble_protocol.dart';
import 'ensemble_session.dart';
import 'widgets/connection_notice.dart';

/// Two-device spread, on the follower: the page beside the leader's, as
/// the leader draws it (markings included), filling the screen. A tap on
/// either side or a swipe turns both devices (the arrow keys and pedals
/// too); a tap on a link or button runs it on the leader. It closes when
/// the spread or the session ends.
class MirrorScreen extends StatefulWidget {
  const MirrorScreen({super.key});

  /// One is up: page turns are for it, not the reader under it.
  static bool get showing => _showing > 0;
  static int _showing = 0;

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const MirrorScreen(),
    ),
  );

  @override
  State<MirrorScreen> createState() => _MirrorScreenState();
}

class _MirrorScreenState extends State<MirrorScreen> {
  final _e = Ensemble.shared;

  @override
  void initState() {
    super.initState();
    MirrorScreen._showing++;
    _e.addListener(_check);
    // MIDI pedals and face gestures.
    _turns = [
      for (final actions in [MidiHub.shared.actions, FaceTurner.shared.actions])
        actions.listen((a) {
          if (_dirOf(a) case final dir when dir != 0) _turn(dir, a);
        }),
    ];
  }

  late final List<StreamSubscription<ReaderAction>> _turns;

  static int _dirOf(ReaderAction? a) => switch (a) {
    ReaderAction.next || ReaderAction.jumpOrTurn || ReaderAction.nextLink => 1,
    ReaderAction.previous || ReaderAction.previousLink => -1,
    _ => 0,
  };

  @override
  void dispose() {
    MirrorScreen._showing--;
    for (final s in _turns) {
      unawaited(s.cancel());
    }
    _e.removeListener(_check);
    super.dispose();
  }

  /// The spread or the session ended: back to where it was.
  void _check() {
    if (!mounted) return;
    if (_e.role != EnsembleRole.follow || !_e.spread) {
      closeOwnRoute(context);
    }
  }

  void _tap(Offset local, Rect page, MirrorFrame f) {
    final at = Offset(
      (local.dx - page.left) / page.width,
      (local.dy - page.top) / page.height,
    );
    final hit = hitMark([for (final m in f.marks) m.at], at, f.aspect);
    if (hit != null) return _e.tapSpread(f.page, at);
    final w = context.size?.width ?? 1;
    _turn(local.dx < w / 3 ? -1 : 1);
  }

  /// Turns both tablets. With the leader out of reach this one goes on
  /// alone: back to the score itself, if it's here, on the page turned to
  /// ([Ensemble.spreadPaused] brings the spread back later). [by] a link
  /// action, the leader follows its link if there is one. Not with a dialog
  /// in front (a file sent to the app).
  void _turn(int dir, [ReaderAction? by]) {
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return;
    final action = linkActions.contains(by) ? by!.name : null;
    if (_e.turnSpread(dir, action: action)) return;
    final st = _e.state;
    final page = _e.mirror?.page;
    if (st == null || page == null || _e.leaderScore == null) return;
    _e.spreadPaused = true;
    Navigator.of(context).pop();
    _e.onLeaderMoved?.call((
      title: st.title,
      uid: st.uid,
      page: page + dir < 0 ? 0 : page + dir,
    ));
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent || enterIsForFocus(event.logicalKey)) {
      return KeyEventResult.ignored;
    }
    // As set in Settings › Page turners; a key set to nothing keeps its
    // usual way.
    final set = InputBindings.shared.actionFor(event.logicalKey);
    final dir = switch (event.logicalKey) {
      _ when set != null => _dirOf(set),
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.arrowDown ||
      LogicalKeyboardKey.pageDown ||
      LogicalKeyboardKey.space ||
      LogicalKeyboardKey.enter => 1,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowUp ||
      LogicalKeyboardKey.pageUp => -1,
      _ => 0,
    };
    if (dir == 0) return KeyEventResult.ignored;
    // Held down, it turns once; the repeats would move the focus.
    final presses = DoublePress.shared;
    if (event is KeyDownEvent &&
        presses.tooSoon((#mirror, dir), presses.timeOf(event)) == null) {
      _turn(dir, set);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: EncoreColors.stage,
        body: ListenableBuilder(
          listenable: _e,
          builder: (context, _) => Stack(
            children: [
              Positioned.fill(child: _page(context.l10n)),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 10,
                left: 12,
                child: const ConnectionNotice(quiet: false),
              ),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 8,
                right: 8,
                child: RoundIconButton(
                  icon: TablerIcons.x,
                  tooltip: context.l10n.commonClose,
                  size: 36,
                  iconSize: 16,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(AppLocalizations l10n) {
    final f = _e.mirror;
    if (f == null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) =>
            _turn(d.localPosition.dx < (context.size?.width ?? 1) / 3 ? -1 : 1),
        child: Center(
          child: Text(
            _e.state == null
                ? l10n.ensembleMirrorWaiting
                : l10n.ensembleMirrorNoPage,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final fitW = size.height * f.aspect <= size.width;
        final w = fitW ? size.height * f.aspect : size.width;
        final h = fitW ? size.height : size.width / f.aspect;
        final page = Rect.fromLTWH(
          (size.width - w) / 2,
          (size.height - h) / 2,
          w,
          h,
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tap(d.localPosition, page, f),
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v.abs() > 200) _turn(v < 0 ? 1 : -1);
          },
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: page,
                child: Image.memory(
                  f.png,
                  gaplessPlayback: true,
                  fit: BoxFit.fill,
                ),
              ),
              for (final m in f.marks) _mark(m, page),
            ],
          ),
        );
      },
    );
  }

  /// A link (circle) or button (pill) where the leader's page has it.
  Widget _mark(MirrorMark m, Rect page) {
    final centre = Offset(
      page.left + m.at.dx * page.width,
      page.top + m.at.dy * page.height,
    );
    const h = 30.0;
    final w = m.button ? 30.0 + m.label.length * 7 : h;
    return Positioned(
      left: centre.dx - w / 2,
      top: centre.dy - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: m.color.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(h / 2),
          ),
          child: Text(
            m.label,
            maxLines: 1,
            style: EncoreText.sans(
              size: TextSize.footnote,
              weight: FontWeight.w700,
              color: Colors.black,
            ),
          ),
        ),
      ),
    );
  }
}
