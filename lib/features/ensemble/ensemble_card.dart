import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/widgets/reader_dialogs.dart';
import '../reader/widgets/reader_segmented.dart';
import '../share/widgets/text_segmented.dart';
import 'widgets/join_panel.dart';
import 'widgets/lead_panel.dart';
import 'widgets/switch_tile.dart';

/// Ensemble (from Tools): lead a session (code and QR) or join one (scan
/// or type), then follow mode and two-device spread. Look and feel only:
/// no devices are found or connected.
class EnsembleCard extends StatefulWidget {
  const EnsembleCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// The sample session code this tablet leads with.
  static const sessionCode = 'K7QM';

  static const followModes = ['Page turns', 'Score changes', 'Both'];

  @override
  State<EnsembleCard> createState() => _EnsembleCardState();
}

class _EnsembleCardState extends State<EnsembleCard> {
  bool _joining = false;
  bool _live = true;
  String? _following;
  int _followMode = 2;
  bool _spread = false;
  bool _rightPage = true;

  void _toast(String message) => widget.onToast?.call(message);

  @override
  Widget build(BuildContext context) {
    final side = _rightPage ? 'right' : 'left';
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
        if (_joining)
          JoinPanel(
            following: _following,
            onScan: () => _toast("The camera isn't connected yet"),
            onJoin: (code) {
              setState(() => _following = code);
              _toast('Following $code');
            },
            onLeave: () => setState(() => _following = null),
          )
        else
          LeadPanel(
            code: EnsembleCard.sessionCode,
            live: _live,
            onStart: () => setState(() => _live = true),
            onEnd: () {
              setState(() => _live = false);
              _toast('Session ended');
            },
          ),
        _label(_joining ? 'FOLLOW' : 'OTHERS FOLLOW'),
        TextSegmented(
          options: EnsembleCard.followModes,
          selected: _followMode,
          onSelect: (i) => setState(() => _followMode = i),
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
                value: _spread,
                onToggle: () => setState(() => _spread = !_spread),
              ),
              if (_spread)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: TextSegmented(
                    options: const ['Left page', 'Right page'],
                    selected: _rightPage ? 1 : 0,
                    onSelect: (i) => setState(() => _rightPage = i == 1),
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
