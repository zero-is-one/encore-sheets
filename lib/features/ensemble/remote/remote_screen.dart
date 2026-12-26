import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/enter_key.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../face/face_turner.dart';
import '../../midi/midi_hub.dart';
import '../../reader/settings/app_prefs.dart';
import '../../reader/settings/double_press.dart';
import '../ensemble_peer.dart';
import '../ensemble_session.dart';
import 'arrow_pad.dart';
import 'device_strip.dart';
import 'go_to_page_dialog.dart';
import 'remote_scores_sheet.dart';

/// The remote control: this device leads without showing a score. Arrows
/// turn every follower's pages (the arrow keys and pedals too), the page number
/// sends them all to a page, Scores picks one every device has, and a tap
/// on a device along the bottom shows its screen here.
///
/// Closing it ends the session.
class RemoteScreen extends StatefulWidget {
  const RemoteScreen({super.key});

  /// It's up: page turns are the players', not the reader's under it.
  static bool get showing => _showing > 0;
  static int _showing = 0;

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const RemoteScreen()));

  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  final _e = Ensemble.shared;

  @override
  void initState() {
    super.initState();
    if (_e.role != EnsembleRole.lead) {
      unawaited(_e.lead(asRemote: true));
    } else {
      _e.update(() => _e.remote = true);
    }
    RemoteScreen._showing++;
    // MIDI pedals and face gestures.
    _turns = [
      for (final actions in [MidiHub.shared.actions, FaceTurner.shared.actions])
        actions.listen(_outside),
    ];
  }

  late final List<StreamSubscription<ReaderAction>> _turns;

  /// Not under the score list or the page number, as the keys.
  void _outside(ReaderAction a) {
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    if (_commandOf(a) case final c?) _send(c);
  }

  static RemoteCommand? _commandOf(ReaderAction a) => switch (a) {
    ReaderAction.next => RemoteCommand.next,
    ReaderAction.previous => RemoteCommand.previous,
    _ => null,
  };

  @override
  void dispose() {
    RemoteScreen._showing--;
    for (final s in _turns) {
      unawaited(s.cancel());
    }
    unawaited(_e.leave());
    super.dispose();
  }

  void _send(RemoteCommand c, {int? page}) => _e.command(c, page: page);

  Future<void> _goToPage() async {
    final page = await askPageNumber(context);
    if (page != null) _send(RemoteCommand.page, page: page - 1);
  }

  void _toggleWatch(EnsemblePeer p) {
    for (final other in _e.peers) {
      if (other != p && other.watched) _e.watch(other, on: false);
    }
    _e.watch(p, on: !p.watched);
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent || enterIsForFocus(event.logicalKey)) {
      return KeyEventResult.ignored;
    }
    // Up and Down are the remote's own; the rest as set in Settings › Page
    // turners.
    final set = InputBindings.shared.actionFor(event.logicalKey);
    final c = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => RemoteCommand.up,
      LogicalKeyboardKey.arrowDown => RemoteCommand.down,
      _ when set != null => _commandOf(set),
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.pageDown ||
      LogicalKeyboardKey.space ||
      LogicalKeyboardKey.enter => RemoteCommand.next,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.pageUp => RemoteCommand.previous,
      _ => null,
    };
    if (c == null) return KeyEventResult.ignored;
    // Held down, it sends once; the repeats would move the focus.
    final presses = DoublePress.shared;
    if (event is KeyDownEvent &&
        presses.tooSoon(c, presses.timeOf(event)) == null) {
      _send(c);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: EncoreColors.stage,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _e,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _topBar(l10n),
                Expanded(child: _middle(l10n)),
                if (_e.peers.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      l10n.ensembleRemoteWatchHint,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                  ),
                  DeviceStrip(peers: _e.peers, onTap: _toggleWatch),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(AppLocalizations l10n) {
    final none = _e.peers.isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        spacing: 8,
        children: [
          IconButton(
            tooltip: l10n.ensembleEndSession,
            icon: const Icon(TablerIcons.x),
            onPressed: () => Navigator.of(context).pop(),
          ),
          SoftButton(
            label: l10n.ensembleRemoteScores,
            icon: TablerIcons.books,
            height: 40,
            radius: 12,
            onTap: none
                ? null
                : () => unawaited(RemoteScoresSheet.open(context)),
          ),
          Expanded(
            child: Text(
              _e.state?.title ?? l10n.ensembleRemoteTitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.serif(size: TextSize.headline),
            ),
          ),
          Text(
            _e.code ?? '····',
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: FontWeight.w700,
              letterSpacing: 3,
              color: EncoreColors.textPrimary,
            ),
          ),
          IconButton(
            tooltip: l10n.ensembleRemoteGoToPage,
            icon: const Icon(TablerIcons.hash),
            onPressed: none ? null : () => unawaited(_goToPage()),
          ),
        ],
      ),
    );
  }

  Widget _middle(AppLocalizations l10n) {
    if (_e.peers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            l10n.ensembleRemoteNoFollowers(_e.code ?? '····'),
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.subhead,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
      );
    }
    final pad = ArrowPad(onCommand: _send);
    final watched = _e.peers.where((p) => p.watched).firstOrNull;
    if (watched == null) return Center(child: pad);
    final screen = _screen(l10n, watched);
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth > box.maxHeight
          ? Row(
              children: [
                Expanded(child: screen),
                Padding(padding: const EdgeInsets.all(16), child: pad),
              ],
            )
          : Column(
              children: [
                Expanded(child: screen),
                Padding(padding: const EdgeInsets.all(12), child: pad),
              ],
            ),
    );
  }

  Widget _screen(AppLocalizations l10n, EnsemblePeer p) => Padding(
    padding: const EdgeInsets.all(12),
    child: Center(
      child: switch (p.frame) {
        final f? => ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(f, gaplessPlayback: true, fit: BoxFit.contain),
        ),
        null => Text(
          l10n.ensembleRemoteWaitingScreen(p.name),
          style: EncoreText.sans(
            size: TextSize.body,
            color: EncoreColors.textTertiary,
          ),
        ),
      },
    ),
  );
}
