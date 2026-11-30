import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/pages/settings_controls.dart';

/// `claude_desktop_config.json` entry that bridges Claude Desktop to the
/// server at [address] with `mcp-remote`.
String claudeDesktopConfig(String address) =>
    '''
{
  "mcpServers": {
    "encore-sheets": {
      "command": "npx",
      "args": ["-y", "mcp-remote", "$address", "--allow-http"]
    }
  }
}''';

/// How to connect Claude Desktop to the server at [address].
class ConnectHowTo extends StatelessWidget {
  const ConnectHowTo(this.address, {super.key});

  final String address;

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.6));
    final config = claudeDesktopConfig(address);
    return SettingsBlock(
      title: 'CONNECT CLAUDE DESKTOP',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'On a computer on the same Wi-Fi, open Claude Desktop › '
            'Settings › Developer › Edit Config, add this to '
            'claude_desktop_config.json and restart Claude (needs Node.js). '
            'A browser page opens: enter a connection code from above.',
            style: muted.copyWith(height: 1.45),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EncoreColors.night,
              borderRadius: BorderRadius.circular(10),
            ),
            child: SelectableText(
              config,
              style: EncoreText.sans(
                size: 12,
                color: EncoreColors.white(0.85),
              ).copyWith(fontFamily: 'monospace', height: 1.4),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: SoftButton(
              icon: TablerIcons.copy,
              label: 'Copy config',
              height: 34,
              radius: 8,
              fontSize: 12.5,
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: config));
                if (context.mounted) showAppToast(context, 'Config copied');
              },
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Settings › Connectors › Add custom connector accepts the '
            'address too, but Claude reaches connectors over the internet, '
            'so that only works if this address is reachable from outside '
            'your network.',
            style: muted.copyWith(height: 1.45),
          ),
        ],
      ),
    );
  }
}
