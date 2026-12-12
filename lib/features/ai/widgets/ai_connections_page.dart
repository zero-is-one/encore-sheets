import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/widgets/reader_dialogs.dart';
import '../mcp_server.dart';
import 'connect_prompt.dart';
import 'proposals_section.dart';
import 'server_section.dart';

/// Tools › Connect an AI: setlists waiting for approval; then, while the
/// server runs, the sentence to tell an assistant so it connects, else a
/// one-line intro (More shows the whole of it); then the assistant (MCP)
/// server this device runs on the local network with its connection code,
/// and the paired assistants.
class AiConnectionsPage extends StatelessWidget {
  const AiConnectionsPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AiServer.changes,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProposalsSection(),
        switch (AiServer.shared.address) {
          final address? => ConnectPromptCard(address: address),
          null => const _Intro(),
        },
        const ServerSection(),
      ],
    ),
  );
}

class _Intro extends StatefulWidget {
  const _Intro();

  @override
  State<_Intro> createState() => _IntroState();
}

class _IntroState extends State<_Intro> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = EncoreText.sans(
      size: 12.5,
      color: EncoreColors.white(0.55),
    ).copyWith(height: 1.45);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: _open
          ? Text(
              '${l10n.settingsAiIntro}\n\n${l10n.settingsAiServerNote}',
              style: muted,
            )
          : Row(
              children: [
                Flexible(child: Text(l10n.aiIntroShort, style: muted)),
                Tap(
                  onTap: () => setState(() => _open = true),
                  radius: 6,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Text(
                      l10n.commonMore,
                      style: muted.copyWith(color: EncoreColors.amber),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Tools › Connect an AI: [AiConnectionsPage] in its own panel.
class AiConnectionsCard extends StatelessWidget {
  const AiConnectionsCard({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => ReaderDialog(
    title: context.l10n.settingsAiConnections,
    width: 520,
    onClose: onClose,
    children: const [AiConnectionsPage(), SizedBox(height: 8)],
  );
}
