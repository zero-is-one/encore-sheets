import 'dart:async';
import 'dart:io';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../ai/ai_store.dart';
import '../../../ai/mcp_server.dart';
import '../../../backup/backup_actions.dart';
import '../../practice/audio/sound.dart';
import '../../widgets/support_card.dart';
import '../../widgets/support_pages.dart';
import '../settings_rows.dart';

/// Settings › More › Advanced options: AI connections, the cache of
/// generated sounds and page images (and Clear), and sharing the device
/// details for support.
class AdvancedPage extends StatefulWidget {
  const AdvancedPage({required this.onAiConnections, super.key});

  final VoidCallback onAiConnections;

  @override
  State<AdvancedPage> createState() => _AdvancedPageState();
}

class _AdvancedPageState extends State<AdvancedPage> {
  int? _cache;

  @override
  void initState() {
    super.initState();
    unawaited(_measure());
  }

  Future<Directory?> _dir() async {
    try {
      return await getTemporaryDirectory();
    } on Object {
      return null;
    }
  }

  Future<void> _measure() async {
    final dir = await _dir();
    var n = 0;
    if (dir != null && dir.existsSync()) {
      for (final e in dir.listSync(recursive: true)) {
        if (e is File) n += e.lengthSync();
      }
    }
    if (mounted) setState(() => _cache = n);
  }

  Future<void> _clear() async {
    final dir = await _dir();
    if (dir != null && dir.existsSync()) {
      for (final e in dir.listSync()) {
        try {
          e.deleteSync(recursive: true);
        } on Object {
          // In use: left for next time.
        }
      }
    }
    clearSoundCache();
    await _measure();
  }

  @override
  Widget build(BuildContext context) {
    final ai = AiStore.shared;
    final server = AiServer.shared;
    return ListenableBuilder(
      listenable: Listenable.merge([ai, server]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsGroup(
            title: 'CONNECTIONS',
            rows: [
              SettingsRow(
                icon: TablerIcons.sparkles,
                label: 'AI connections',
                value: ai.pending.isNotEmpty
                    ? '${ai.pending.length} to approve'
                    : !server.running
                    ? 'Off'
                    : '${ai.assistants.length} connected',
                opens: true,
                onTap: widget.onAiConnections,
              ),
            ],
          ),
          SettingsGroup(
            title: 'STORAGE',
            rows: [
              SettingsRow(
                icon: TablerIcons.photo,
                label: 'Cache',
                value: _cache == null ? '…' : formatBytes(_cache!),
                action: 'Clear',
                onTap: _clear,
              ),
              SettingsRow(
                icon: TablerIcons.bug,
                label: 'Share diagnostics',
                action: 'Share',
                onTap: () => SharePlus.instance.share(
                  ShareParams(
                    subject: 'Encore Sheets diagnostics',
                    text: deviceInformation(context, SupportCard.version),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
