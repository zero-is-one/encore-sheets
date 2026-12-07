import 'dart:async';
import 'dart:io';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../backup/backup_actions.dart';
import '../../practice/audio/sound.dart';
import '../../widgets/support_pages.dart';
import '../settings_rows.dart';

/// Settings › Storage › Cache: the size of the generated sounds and page
/// images, and Clear.
class CacheRow extends StatefulWidget {
  const CacheRow({super.key});

  @override
  State<CacheRow> createState() => _CacheRowState();
}

class _CacheRowState extends State<CacheRow> {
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
  Widget build(BuildContext context) => SettingsRow(
    icon: TablerIcons.photo,
    label: context.l10n.settingsCache,
    value: _cache == null ? '…' : formatBytes(_cache!),
    action: context.l10n.commonClear,
    onTap: _clear,
  );
}

/// Settings › Storage › Share diagnostics: the device details, for support.
class DiagnosticsRow extends StatelessWidget {
  const DiagnosticsRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsRow(
      icon: TablerIcons.bug,
      label: l10n.settingsShareDiagnostics,
      action: l10n.commonShare,
      onTap: () => SharePlus.instance.share(
        ShareParams(
          subject: l10n.settingsDiagnosticsSubject,
          text: deviceInformation(context),
        ),
      ),
    );
  }
}
