import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/widgets/reader_dialogs.dart';
import '../reader/widgets/reader_segmented.dart';
import '../share/widgets/text_segmented.dart';
import 'ensemble_session.dart';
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

  static const followModes = Ensemble.followModes;

  @override
  State<EnsembleCard> createState() => _EnsembleCardState();
}

class _EnsembleCardState extends State<EnsembleCard> {
  final _e = Ensemble.shared;
  late bool _joining = _e.role == EnsembleRole.follow;
  bool _busy = false;

  void _toast(String message) => widget.onToast?.call(message);

  bool get _locked => Restrictions.shared.locks(Restriction.connections);

  Future<void> _run(Future<void> Function() work) async {
    if (_locked) return _toast('Connections are locked by Restrictions');
    setState(() => _busy = true);
    try {
      await work();
    } on Object catch (e) {
      _toast('Network error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(String code) => _run(() async {
    final ok = await _e.join(code);
    _toast(ok ? 'Following $code' : 'No session $code on this network');
  });

  Future<void> _scan() async {
    final shot = await ImagePicker().pickImage(source: ImageSource.camera);
    if (shot == null) return;
    final text = readQr(await shot.readAsBytes());
    final code = text == null ? null : ensembleCodeIn(text);
    if (code == null) return _toast('No session code in that photo');
    await _join(code);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: _e, builder: (context, _) => _card());
  }

  Widget _card() {
    final side = _e.rightPage ? 'right' : 'left';
    final page = _e.state?.page;
    return ReaderDialog(
      eyebrow: 'TOOLS',
      title: 'Ensemble',
      width: 480,
      onClose: widget.onClose,
      children: [
        const SizedBox(height: 20),
        ReaderSegmented(
          options: const [
            (TablerIcons.broadcast, 'Lead'),
            (TablerIcons.users, 'Join'),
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
            page: page == null ? null : page + 1,
            onStart: () => unawaited(_run(_e.lead)),
            onEnd: () {
              unawaited(_e.leave());
              _toast('Session ended');
            },
          ),
        _label(_joining ? 'FOLLOW' : 'OTHERS FOLLOW'),
        TextSegmented(
          options: EnsembleCard.followModes,
          selected: _e.followMode,
          onSelect: (i) => _e.update(() => _e.followMode = i),
        ),
        _label('SPREAD MODE'),
        Container(
          decoration: BoxDecoration(
            color: EncoreColors.white(0.05),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchTile(
                icon: TablerIcons.book_2,
                label: 'Two-device spread',
                subtitle: 'This tablet shows the $side-hand page',
                value: _e.spread,
                onToggle: () => _e.update(() => _e.spread = !_e.spread),
              ),
              if (_e.spread)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: TextSegmented(
                    options: const ['Left page', 'Right page'],
                    selected: _e.rightPage ? 1 : 0,
                    onSelect: (i) => _e.update(() => _e.rightPage = i == 1),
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
    child: Text(text, style: EncoreText.label(color: EncoreColors.white(0.45))),
  );
}
