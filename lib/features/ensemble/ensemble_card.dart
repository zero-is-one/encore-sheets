import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_settings.dart';
import '../../core/l10n/friendly_error.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/widgets/reader_dialogs.dart';
import '../reader/widgets/reader_segmented.dart';
import '../share/widgets/text_segmented.dart';
import 'ensemble_peer.dart';
import 'ensemble_session.dart';
import 'mirror_screen.dart';
import 'remote/remote_screen.dart';
import 'widgets/join_panel.dart';
import 'widgets/lead_panel.dart';
import 'widgets/qr_pattern.dart';
import 'widgets/switch_tile.dart';

/// Ensemble (from Tools): lead a session (code and QR) or join one (scan
/// or type), then follow mode and two-device spread. Devices find each
/// other on the same Wi-Fi network ([Ensemble]).
class EnsembleCard extends StatefulWidget {
  const EnsembleCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// The follow-mode choices, by [Ensemble.followMode] index.
  static List<String> followModes(AppLocalizations l10n) => [
    l10n.ensembleFollowPageTurns,
    l10n.ensembleFollowScoreChanges,
    l10n.ensembleFollowBoth,
  ];

  @override
  State<EnsembleCard> createState() => _EnsembleCardState();
}

class _EnsembleCardState extends State<EnsembleCard> {
  final _e = Ensemble.shared;
  late bool _joining = _e.role == EnsembleRole.follow;
  bool _busy = false;

  /// Scan code was refused the camera: a notice says how to allow it.
  bool _cameraOff = false;

  void _toast(String message) => widget.onToast?.call(message);

  bool get _locked => Restrictions.shared.locks(Restriction.connections);

  Future<void> _run(Future<void> Function() work) async {
    if (_locked) return _toast(context.l10n.ensembleLockedByRestrictions);
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      await work();
    } on Object catch (e) {
      _toast(l10n.ensembleNetworkError(friendlyError(l10n, e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(String code) => _run(() async {
    final l10n = context.l10n;
    final ok = await _e.join(code);
    _toast(ok ? l10n.ensembleFollowing(code) : l10n.ensembleNoSession(code));
  });

  Future<void> _scan() async {
    final XFile? shot;
    try {
      shot = await ImagePicker().pickImage(source: ImageSource.camera);
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (_cameraRefused(e)) return setState(() => _cameraOff = true);
      return _toast(friendlyError(context.l10n, e));
    }
    if (_cameraOff && mounted) setState(() => _cameraOff = false);
    if (shot == null) return;
    final text = readQr(await shot.readAsBytes());
    final code = text == null ? null : ensembleCodeIn(text);
    if (!mounted) return;
    if (code == null) return _toast(context.l10n.ensembleNoCodeInPhoto);
    await _join(code);
  }

  /// The camera was refused ("camera_access_denied" and the like).
  static bool _cameraRefused(PlatformException e) {
    final code = e.code.toLowerCase();
    return code.contains('denied') ||
        code.contains('permission') ||
        code.contains('restricted');
  }

  void _remote() {
    if (_locked) return _toast(context.l10n.ensembleLockedByRestrictions);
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
    final following = _e.role == EnsembleRole.follow;
    final missing = following && _e.state != null && _e.leaderScore == null;
    return ReaderDialog(
      eyebrow: l10n.ensembleEyebrow,
      title: l10n.ensembleTitle,
      width: 480,
      onClose: widget.onClose,
      children: [
        const SizedBox(height: 20),
        ReaderSegmented(
          options: [
            (TablerIcons.broadcast, l10n.ensembleLead),
            (TablerIcons.users, l10n.ensembleJoin),
          ],
          selected: _joining ? 1 : 0,
          onSelect: (i) => setState(() => _joining = i == 1),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: EncoreColors.amber),
            ),
          )
        else if (_joining)
          JoinPanel(
            following: _e.role == EnsembleRole.follow ? _e.code : null,
            onScan: () => unawaited(_scan()),
            onJoin: (code) => unawaited(_join(code)),
            onLeave: () => unawaited(_e.leave()),
          )
        else
          LeadPanel(
            code: _e.code ?? '····',
            live: _e.role == EnsembleRole.lead,
            followers: _e.peers,
            onStart: () => unawaited(_run(_e.lead)),
            onRemote: _remote,
            onSendCopy: (p) => unawaited(_sendCopy(p)),
            onEnd: () {
              unawaited(_e.leave());
              _toast(l10n.ensembleSessionEnded);
            },
          ),
        if (_joining && _cameraOff && !_busy) ...[
          const SizedBox(height: 12),
          _CameraOffNotice(l10n),
        ],
        if (_joining && missing) ...[
          const SizedBox(height: 12),
          Text(
            l10n.ensembleNoCopyHere(_e.state!.title),
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
          const SizedBox(height: 8),
          SoftButton(
            label: l10n.ensembleAskForCopy,
            icon: TablerIcons.file_download,
            height: 40,
            radius: 12,
            onTap: _askForCopy,
          ),
        ],
        _label(
          _joining
              ? l10n.ensembleFollowHeading
              : l10n.ensembleOthersFollowHeading,
        ),
        TextSegmented(
          options: EnsembleCard.followModes(l10n),
          selected: _e.followMode,
          onSelect: (i) => _e.update(() => _e.followMode = i),
        ),
        _label(l10n.ensembleSpreadHeading),
        Container(
          decoration: BoxDecoration(
            color: EncoreColors.fill,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchTile(
                icon: TablerIcons.book_2,
                label: l10n.ensembleSpread,
                subtitle: _e.rightPage
                    ? l10n.ensembleSpreadShowsRight
                    : l10n.ensembleSpreadShowsLeft,
                value: _e.spread,
                onToggle: _toggleSpread,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Text(
                  l10n.ensembleSpreadHint,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
              if (_e.spread)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: TextSegmented(
                    options: [l10n.ensembleLeftPage, l10n.ensembleRightPage],
                    selected: _e.rightPage ? 1 : 0,
                    onSelect: (i) => _e
                      ..rightPage = i == 1
                      ..reportSpread(),
                  ),
                ),
              if (_e.spread && following)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: SoftButton(
                    label: l10n.ensembleShowSpread,
                    icon: TablerIcons.book_2,
                    height: 40,
                    radius: 12,
                    onTap: _showSpread,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(text, style: EncoreText.label()),
  );
}

/// Shown after Scan code was refused the camera: how to allow it, and
/// that the code can be typed instead.
class _CameraOffNotice extends StatelessWidget {
  const _CameraOffNotice(this.l10n);

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: EncoreColors.rose.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: EncoreColors.rose.withValues(alpha: 0.3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const AppIcon(
              TablerIcons.camera_off,
              size: 16,
              color: EncoreColors.rose,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.ensembleCameraOffTitle,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          l10n.ensembleCameraOff,
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        SoftButton(
          label: l10n.ensembleOpenSystemSettings,
          icon: TablerIcons.external_link,
          height: 40,
          radius: 12,
          onTap: () => unawaited(openAppSettings()),
        ),
      ],
    ),
  );
}
