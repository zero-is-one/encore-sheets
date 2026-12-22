import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Join someone: Scan code (without [onScan], no camera to scan with), or
/// type the 4-character code and Join.
class JoinPanel extends StatefulWidget {
  const JoinPanel({required this.onJoin, required this.onScan, super.key});

  final ValueChanged<String> onJoin;
  final VoidCallback? onScan;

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
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 16),
          child: Text(
            l10n.ensembleJoinIntro,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
        if (widget.onScan case final scan?)
          AmberButton(
            label: l10n.ensembleScanCode,
            icon: TablerIcons.scan,
            height: 44,
            radius: 12,
            fontSize: 14,
            expand: true,
            onTap: scan,
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(4, widget.onScan == null ? 0 : 20, 4, 8),
          child: Text(l10n.ensembleTypeCode, style: EncoreText.label()),
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: AlignmentDirectional.centerStart,
                decoration: BoxDecoration(
                  color: EncoreColors.fill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: EncoreColors.border),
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
                    size: TextSize.subhead,
                    weight: FontWeight.w600,
                    letterSpacing: 4,
                  ),
                  decoration: InputDecoration.collapsed(
                    hintText: 'K7QM',
                    hintStyle: EncoreText.sans(
                      size: TextSize.subhead,
                      letterSpacing: 4,
                      color: EncoreColors.textMuted,
                    ),
                  ).copyWith(counterText: ''),
                ),
              ),
            ),
            SoftButton(
              label: l10n.ensembleJoin,
              height: 44,
              radius: 12,
              active: _ready,
              onTap: _ready ? _join : null,
            ),
          ],
        ),
      ],
    );
  }
}
