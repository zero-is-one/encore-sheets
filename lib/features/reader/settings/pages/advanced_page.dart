import 'dart:async';
import 'dart:io';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../ai/ai_store.dart';
import '../../../ai/mcp_server.dart';
import '../../../backup/backup_actions.dart';
import '../../practice/audio/sound.dart';
import '../../widgets/support_card.dart';
import '../../widgets/support_pages.dart';
import '../settings_rows.dart';
import 'build_info_group.dart';

/// Settings › More › Advanced options: AI connections, the cache of
/// generated sounds and page images (and Clear), sharing the device
/// details for support, and which build this is.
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
    final l10n = context.l10n;
    final ai = AiStore.shared;
    final server = AiServer.shared;
    return ListenableBuilder(
      listenable: Listenable.merge([ai, server]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsGroup(
            title: l10n.settingsGroupConnections,
            rows: [
              SettingsRow(
                icon: TablerIcons.sparkles,
                label: l10n.settingsAiConnections,
                value: ai.pending.isNotEmpty
                    ? l10n.settingsAiPendingCount(ai.pending.length)
                    : !server.running
                    ? l10n.commonOff
                    : l10n.settingsAiConnectedCount(ai.assistants.length),
                opens: true,
                onTap: widget.onAiConnections,
              ),
            ],
          ),
          SettingsGroup(
            title: l10n.settingsGroupStorage,
            rows: [
              SettingsRow(
                icon: TablerIcons.photo,
                label: l10n.settingsCache,
                value: _cache == null ? '…' : formatBytes(_cache!),
                action: l10n.commonClear,
                onTap: _clear,
              ),
              SettingsRow(
                icon: TablerIcons.bug,
                label: l10n.settingsShareDiagnostics,
                action: l10n.commonShare,
                onTap: () => SharePlus.instance.share(
                  ShareParams(
                    subject: l10n.settingsDiagnosticsSubject,
                    text: deviceInformation(context, SupportCard.version),
                  ),
                ),
              ),
            ],
          ),
          const BuildInfoGroup(),
        ],
      ),
    );
  }
}
