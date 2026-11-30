import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app_prefs.dart';
import '../settings_rows.dart';

/// Settings › More › Advanced options: AI connections, plus a few storage
/// rows (UI only).
class AdvancedPage extends StatelessWidget {
  const AdvancedPage({required this.onAiConnections, super.key});

  final VoidCallback onAiConnections;

  @override
  Widget build(BuildContext context) {
    final ai = AiConnections.shared;
    return ListenableBuilder(
      listenable: ai,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsGroup(
            title: 'CONNECTIONS',
            rows: [
              SettingsRow(
                icon: TablerIcons.sparkles,
                label: 'AI connections',
                value: ai.assistants.isEmpty
                    ? 'Off'
                    : '${ai.assistants.length} connected',
                opens: true,
                onTap: onAiConnections,
              ),
            ],
          ),
          const SettingsGroup(
            title: 'STORAGE',
            rows: [
              SettingsRow(
                icon: TablerIcons.photo,
                label: 'Page image cache',
                value: '312 MB',
                action: 'Clear',
              ),
              SettingsRow(
                icon: TablerIcons.bug,
                label: 'Send diagnostics',
                toggle: false,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
