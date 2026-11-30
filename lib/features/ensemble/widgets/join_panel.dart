import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Joining a session: Scan code, or type the 4-character code and Join.
/// Once [following] is set, shows it with Leave.
class JoinPanel extends StatefulWidget {
  const JoinPanel({
    required this.following,
    required this.onJoin,
    required this.onLeave,
    required this.onScan,
    super.key,
  });

  /// The code of the session being followed, or null.
  final String? following;
  final ValueChanged<String> onJoin;
  final VoidCallback onLeave;
  final VoidCallback onScan;

  @override
  State<JoinPanel> createState() => _JoinPanelState();
}

class _JoinPanelState extends State<JoinPanel> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  bool get _ready => _code.text.trim().length == 4;

  void _join() {
    if (!_ready) return;
    widget.onJoin(_code.text.trim().toUpperCase());
    _code.clear();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.following case final code?) return _followingBox(code);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        AmberButton(
          label: 'Scan code',
          icon: TablerIcons.scan,
          height: 44,
          radius: 12,
          fontSize: 14,
          expand: true,
          onTap: widget.onScan,
        ),
        const SizedBox(height: 14),
        Text(
          'Or type the code on the leader’s screen',
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
        ),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: EncoreColors.white(0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: EncoreColors.white(0.1)),
                ),
                child: TextField(
                  controller: _code,
                  maxLength: 4,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                  ],
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _join(),
                  cursorColor: EncoreColors.amber,
                  style: EncoreText.sans(
                    size: 16,
                    weight: FontWeight.w600,
                    letterSpacing: 4,
                  ),
                  decoration: InputDecoration.collapsed(
                    hintText: 'K7QM',
                    hintStyle: EncoreText.sans(
                      size: 16,
                      letterSpacing: 4,
                      color: EncoreColors.white(0.25),
                    ),
                  ).copyWith(counterText: ''),
                ),
              ),
            ),
            Opacity(
              opacity: _ready ? 1 : 0.4,
              child: SoftButton(
                label: 'Join',
                height: 44,
                radius: 12,
                active: _ready,
                onTap: _join,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _followingBox(String code) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: EncoreColors.emerald.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.emerald.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const AppIcon(
            TablerIcons.antenna,
            size: 16,
            color: EncoreColors.emerald,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Following $code',
                  style: EncoreText.sans(size: 14, weight: FontWeight.w600),
                ),
                Text(
                  'Pages turn when the leader turns',
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.55),
                  ),
                ),
              ],
            ),
          ),
          SoftButton(
            label: 'Leave',
            height: 34,
            radius: 10,
            fontSize: 12.5,
            horizontal: 12,
            onTap: widget.onLeave,
          ),
        ],
      ),
    ),
  );
}
