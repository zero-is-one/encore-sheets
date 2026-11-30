import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../app_prefs.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Settings › More › Advanced options › AI connections: connect a
/// self-hosted MCP server so an assistant can propose setlists. Server
/// address, a one-time connection code, connected assistants with
/// Revoke, and Sync now (which checks the server answers; the assistant
/// protocol isn't built yet).
class AiConnectionsPage extends StatefulWidget {
  const AiConnectionsPage({super.key});

  @override
  State<AiConnectionsPage> createState() => _AiConnectionsPageState();
}

class _AiConnectionsPageState extends State<AiConnectionsPage> {
  final _ai = AiConnections.shared;
  late final _server = TextEditingController(text: _ai.server);

  @override
  void dispose() {
    _server.dispose();
    super.dispose();
  }

  /// Checks the server answers. What an assistant then reads and proposes
  /// isn't defined yet (see reference/functional-notes.md).
  Future<void> _syncNow() async {
    _ai.update(() => _ai.syncing = true);
    String result;
    try {
      final uri = Uri.parse(_server.text.trim());
      final r = await http.get(uri).timeout(const Duration(seconds: 8));
      result = r.statusCode < 500
          ? 'Reached the server just now'
          : 'Server error ${r.statusCode}';
    } on Object {
      result = "Couldn't reach the server";
    }
    if (!mounted) return;
    _ai.update(() {
      _ai.syncing = false;
      _ai.lastSync = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55));
    return ListenableBuilder(
      listenable: _ai,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Text(
            "An assistant can see your scores' titles, composers and "
            'lengths, and propose setlists. It never changes anything on '
            'its own: you approve each proposal.',
            style: muted.copyWith(height: 1.45),
          ),
          SettingsBlock(
            title: 'SERVER',
            child: TextField(
              controller: _server,
              onChanged: (v) => _ai.server = v,
              style: EncoreText.sans(size: 14),
              decoration: InputDecoration(
                hintText: 'https://mcp.example.org',
                isDense: true,
                filled: true,
                fillColor: EncoreColors.white(0.06),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SettingsBlock(
            title: 'CONNECTION CODE',
            child: _ai.code == null
                ? SoftButton(
                    icon: TablerIcons.key,
                    label: 'Generate connection code',
                    height: 40,
                    radius: 12,
                    onTap: () => _ai.update(() => _ai.code = 'ENC-4F7K-92QD'),
                  )
                : Row(
                    children: [
                      Text(
                        _ai.code!,
                        style: EncoreText.sans(
                          size: 20,
                          weight: FontWeight.w600,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Enter it in the assistant within 10 minutes.',
                          style: muted,
                        ),
                      ),
                    ],
                  ),
          ),
          SettingsGroup(
            title: 'CONNECTED ASSISTANTS',
            rows: [
              for (final a in _ai.assistants)
                SettingsRow(
                  icon: TablerIcons.sparkles,
                  label: a,
                  action: 'Revoke',
                  onTap: () => _ai.update(() => _ai.assistants.remove(a)),
                ),
              if (_ai.assistants.isEmpty)
                const SettingsRow(
                  icon: TablerIcons.plug_connected_x,
                  label: 'None connected',
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  _ai.syncing ? 'Syncing…' : 'Last sync: ${_ai.lastSync}',
                  style: muted,
                ),
              ),
              SoftButton(
                icon: TablerIcons.refresh,
                label: 'Sync now',
                height: 38,
                radius: 10,
                fontSize: 13,
                onTap: _ai.syncing ? null : _syncNow,
              ),
            ],
          ),
          const SettingsNote(
            'Proposed setlists will appear for you to approve or discard.',
          ),
        ],
      ),
    );
  }
}
