import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_settings.dart';
import '../../core/app_work.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/score.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/settings/pages/ask_passcode.dart';
import '../reader/settings/restrictions.dart';
import '../reader/widgets/reader_dialogs.dart';
import '../report/problem_messages.dart';
import 'ensemble_peer.dart';
import 'ensemble_protocol.dart';
import 'ensemble_session.dart';
import 'mirror_screen.dart';
import 'remote/remote_screen.dart';
import 'widgets/card_notice.dart';
import 'widgets/connection_notice.dart';
import 'widgets/doors_panel.dart';
import 'widgets/follow_panel.dart';
import 'widgets/join_panel.dart';
import 'widgets/lead_panel.dart';
import 'widgets/qr_pattern.dart';
import 'widgets/sharing_status.dart';
import 'widgets/start_panel.dart';

/// Ensemble (from Tools), one screen per state. Not in a session: what
/// will this device do? Lead from this score, Join someone (scan or type
/// the code), or Be the remote. Leading: the code, who follows, End.
/// Following: what this tablet takes from the leader, being the other
/// page of its spread, Leave. Devices find each other on the same Wi-Fi
/// network ([Ensemble]).
class EnsembleCard extends StatefulWidget {
  const EnsembleCard({
    required this.onClose,
    this.score,
    this.inSetlist = false,
    this.onToast,
    super.key,
  });

  /// The score open in the reader, and whether it's read from a setlist.
  final Score? score;
  final bool inSetlist;

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  @override
  State<EnsembleCard> createState() => _EnsembleCardState();
}

enum _Step { doors, start, join }

class _EnsembleCardState extends State<EnsembleCard> {
  final _e = Ensemble.shared;

  /// Not in a session: the step behind a door that's open.
  _Step _step = _Step.doors;
  bool _busy = false;

  /// Why the last try to join didn't work, shown under the code.
  EnsembleJoin? _failed;

  /// Scan code was refused the camera: a notice says how to allow it.
  bool _cameraOff = false;

  void _toast(String message) => widget.onToast?.call(message);

  /// Opening the card asked for the passcode; this asks again only if it
  /// has locked since.
  Future<bool> _allowed() async =>
      await askPasscode(context, LockedTool.ensemble) && mounted;

  Future<void> _run(Future<void> Function() work) async {
    if (!await _allowed() || !mounted) return;
    final l10n = context.l10n;
    final overlay = appOverlay(context);
    setState(() => _busy = true);
    try {
      await work();
    } on Object catch (e, stack) {
      showProblemToast(
        overlay,
        'connecting an ensemble',
        e,
        stack,
        l10n.ensembleNetworkError,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// [invite] is from a typed code or a scanned link, which may say where to
  /// connect directly.
  Future<void> _join(EnsembleInvite invite) => _run(() async {
    final l10n = context.l10n;
    final went = await _e.join(
      invite.code,
      addresses: invite.addresses,
      port: invite.port,
    );
    if (mounted) {
      setState(() => _failed = went == EnsembleJoin.joined ? null : went);
    }
    if (went == EnsembleJoin.joined) {
      _toast(l10n.ensembleFollowing(invite.code));
    }
  });

  Future<void> _scan() async {
    final XFile? shot;
    try {
      shot = await AppWork.during(
        () => ImagePicker().pickImage(source: ImageSource.camera),
      );
    } on PlatformException catch (e, stack) {
      if (!mounted) return;
      if (_cameraRefused(e)) return setState(() => _cameraOff = true);
      return showProblemToast(
        appOverlay(context),
        'scanning an ensemble code',
        e,
        stack,
        (reason) => reason,
      );
    }
    if (_cameraOff && mounted) setState(() => _cameraOff = false);
    if (shot == null) return;
    final text = readQr(await shot.readAsBytes());
    final invite = text == null ? null : EnsembleInvite.parse(text);
    if (!mounted) return;
    if (invite == null) return _toast(context.l10n.ensembleNoCodeInPhoto);
    await _join(invite);
  }

  /// The camera was refused ("camera_access_denied" and the like).
  static bool _cameraRefused(PlatformException e) {
    final code = e.code.toLowerCase();
    return code.contains('denied') ||
        code.contains('permission') ||
        code.contains('restricted');
  }

  Future<void> _askToLead() async {
    if (await _allowed()) setState(() => _step = _Step.start);
  }

  Future<void> _lead() => _run(() async {
    final p = _e.prefs;
    await _e.lead(reads: p.reads, markings: p.markings, keep: p.keep);
    // After End session: the doors again.
    _step = _Step.doors;
  });

  Future<void> _remote() async {
    if (!await _allowed() || !mounted) return;
    widget.onClose();
    unawaited(RemoteScreen.open(context));
  }

  Future<void> _sendCopy(EnsemblePeer p) async {
    final l10n = context.l10n;
    if (await _e.sendCopy(p)) _toast(l10n.ensembleCopySent);
  }

  void _askForCopy() {
    _e.askForCopy();
    _toast(context.l10n.ensembleCopyAsked);
  }

  void _toggleSpread() {
    _e
      ..spread = !_e.spread
      ..reportSpread();
    if (_e.spread && _e.role == EnsembleRole.follow) _showSpread();
  }

  void _showSpread() {
    widget.onClose();
    unawaited(MirrorScreen.open(context));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _e,
      builder: (context, _) => _card(context.l10n),
    );
  }

  Widget _card(AppLocalizations l10n) {
    final leading = _e.role == EnsembleRole.lead;
    final following = _e.role == EnsembleRole.follow;
    final idle = !leading && !following;
    final joinStep = _step == _Step.join && idle;
    final startStep = _step == _Step.start && idle;
    final (eyebrow, title) = leading
        ? (l10n.ensembleYouLead, l10n.ensembleSessionTitle(_e.code ?? '····'))
        : following
        ? (l10n.ensembleYouFollow, _e.leaderName ?? _e.code ?? '')
        : joinStep
        ? (l10n.ensembleEyebrow, l10n.ensembleJoinDoor)
        : startStep
        ? (l10n.ensembleLeadDoor.toUpperCase(), l10n.ensembleStartTitle)
        : (l10n.ensembleEyebrow, l10n.ensembleTitle);
    return ReaderDialog(
      eyebrow: eyebrow,
      title: title,
      width: 480,
      onClose: widget.onClose,
      onBack: (joinStep || startStep) && !_busy
          ? () => setState(() {
              _step = _Step.doors;
              _cameraOff = false;
              _failed = null;
            })
          : null,
      children: [
        if (following && _e.code != null)
          Text(
            l10n.ensembleSessionTitle(_e.code!),
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
        const SizedBox(height: 12),
        if (_busy)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: EncoreColors.amber),
            ),
          )
        else if (leading)
          LeadPanel(
            code: _e.code ?? '····',
            followers: _e.peers,
            reads: _e.reads,
            mayKeep: _e.mayKeep,
            invite: _e.invite,
            onSendCopy: (p) => unawaited(_sendCopy(p)),
            onEnd: () {
              unawaited(_e.leave());
              _toast(l10n.ensembleSessionEnded);
            },
          )
        else if (following) ...[
          if (_e.away) ...[
            const Center(child: ConnectionNotice(quiet: false)),
            const SizedBox(height: 4),
          ],
          if (_e.leaderVersion < EnsembleVersion.current)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                l10n.ensembleOlderLeader(_e.leaderName ?? ''),
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textTertiary,
                ),
              ),
            ),
          _followPanel(),
        ] else if (startStep)
          StartPanel(
            prefs: _e.prefs,
            inSetlist: widget.inSetlist,
            onStart: () => unawaited(_lead()),
          )
        else if (joinStep) ...[
          JoinPanel(
            // Not on a computer, which has no camera to take the photo with.
            onScan: ImagePicker().supportsImageSource(ImageSource.camera)
                ? () => unawaited(_scan())
                : null,
            onJoin: (code) => unawaited(_join(EnsembleInvite(code))),
          ),
          if (_failed case final why?) ...[
            const SizedBox(height: 12),
            JoinFailedNotice(update: why == EnsembleJoin.update),
          ],
          if (_cameraOff) ...[
            const SizedBox(height: 12),
            // Allow the camera, or type the code instead.
            CardNotice(
              icon: TablerIcons.camera_off,
              title: l10n.ensembleCameraOffTitle,
              body: l10n.ensembleCameraOff,
              action: SoftButton(
                label: l10n.ensembleOpenSystemSettings,
                icon: TablerIcons.external_link,
                height: 40,
                radius: 12,
                onTap: () => unawaited(openAppSettings()),
              ),
            ),
          ],
        ] else
          DoorsPanel(
            onLead: _askToLead,
            onJoin: () => setState(() => _step = _Step.join),
            onRemote: _remote,
          ),
      ],
    );
  }

  Widget _followPanel() {
    final st = _e.state;
    return FollowPanel(
      leader: _e.leaderName ?? '',
      pages: _e.followsPages,
      scores: _e.followsScores,
      spread: _e.spread,
      rightPage: _e.rightPage,
      missingTitle:
          st != null && !_e.coming && !_e.noSpace && _e.leaderScore == null
          ? st.title
          : null,
      status: switch (widget.score) {
        final s? => SharingStatus(session: _e, score: s),
        null => null,
      },
      onPages: () => _e.update(() => _e.followsPages = !_e.followsPages),
      onScores: () => _e.update(() => _e.followsScores = !_e.followsScores),
      onSpread: _toggleSpread,
      onSide: (right) => _e
        ..rightPage = right
        ..reportSpread(),
      onShowPage: _showSpread,
      onAskForCopy: _askForCopy,
      onLeave: () {
        _step = _Step.doors;
        unawaited(_e.leave());
      },
    );
  }
}
