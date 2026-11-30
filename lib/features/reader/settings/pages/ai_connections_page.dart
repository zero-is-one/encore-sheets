import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../ai/mcp_server.dart';
import '../../../ai/widgets/connect_howto.dart';
import '../../../ai/widgets/proposals_section.dart';
import '../../../ai/widgets/server_section.dart';
import 'settings_controls.dart';

/// Settings › More › Advanced options › AI connections: setlists waiting
/// for approval, the assistant (MCP) server this device runs on the local
/// network, connection codes, paired assistants, and how to connect
/// Claude Desktop.
class AiConnectionsPage extends StatelessWidget {
  const AiConnectionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55));
    return ListenableBuilder(
      listenable: AiServer.changes,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ProposalsSection(),
          const SizedBox(height: 10),
          Text(
            'Turn on the server and an assistant such as Claude Desktop on '
            "the same network can see your scores' and setlists' titles, "
            'composers and lengths, and propose setlists. It never sees '
            'your PDFs, markings or recordings, and never changes anything '
            'on its own: you approve each proposal here. Encore Sheets '
            'itself sends nothing to the cloud.',
            style: muted.copyWith(height: 1.45),
          ),
          const ServerSection(),
          if (AiServer.shared.address case final a?) ConnectHowTo(a),
          const SettingsNote(
            'The server runs only while Encore Sheets is open, and stops '
            'when it goes to the background.',
          ),
        ],
      ),
    );
  }
}
