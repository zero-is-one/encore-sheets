import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Tools › Connect an AI: the sentence to paste into an assistant's chat
/// so it adds this device's MCP server, with a button that copies it.
class ConnectPromptCard extends StatelessWidget {
  const ConnectPromptCard({required this.address, super.key});

  final String address;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final prompt = l10n.aiConnectPrompt(address);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: EncoreColors.amber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.aiConnectPromptTitle,
            style: EncoreText.label(color: EncoreColors.amber),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SelectableText(
                  prompt,
                  style: EncoreText.sans(size: TextSize.body, height: 1.45),
                ),
              ),
              const SizedBox(width: 10),
              AmberButton(
                label: l10n.commonCopy,
                icon: TablerIcons.copy,
                height: 34,
                radius: 9,
                fontSize: 13,
                horizontal: 11,
                onTap: () => unawaited(_copy(context, prompt)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context, String prompt) async {
    final copied = context.l10n.aiConnectPromptCopied;
    await Clipboard.setData(ClipboardData(text: prompt));
    if (context.mounted) showAppToast(context, copied);
  }
}
