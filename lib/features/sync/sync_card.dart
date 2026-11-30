import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/relative_time.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../backup/backup_actions.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/settings/settings_rows.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'sync_engine.dart';
import 'widgets/method_details.dart';
import 'widgets/sync_method_card.dart';
import 'widgets/sync_status.dart';

export 'sync_engine.dart' show SyncMethod;

extension on SyncMethod {
  IconData get icon => switch (this) {
    SyncMethod.nearby => TablerIcons.devices,
    SyncMethod.webDav => TablerIcons.server,
    SyncMethod.iCloud => TablerIcons.brand_apple,
  };

  String get title => switch (this) {
    SyncMethod.nearby => 'Nearby device',
    SyncMethod.webDav => 'WebDAV folder',
    SyncMethod.iCloud => 'iCloud Drive',
  };

  String get description => switch (this) {
    SyncMethod.nearby =>
      'Straight to a paired tablet or Mac on the same network',
    SyncMethod.webDav => 'Your own server or Nextcloud folder',
    SyncMethod.iCloud => 'iPad and Mac only',
  };
}

/// Sync (tap the sync status in Tools): last sync and Sync now, the method
/// cards, and what syncs. WebDAV syncs the library through a folder on
/// your server: whichever side changed since the last sync wins (the
/// newer if both did), and a snapshot is kept before replacing anything.
class SyncCard extends StatefulWidget {
  const SyncCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  @override
  State<SyncCard> createState() => _SyncCardState();
}

class _SyncCardState extends State<SyncCard> {
  final _s = SyncSettings.shared;
  bool _syncing = false;

  void _toast(String message) => widget.onToast?.call(message);

  bool get _locked => Restrictions.shared.locks(Restriction.connections);

  String get _status {
    final at = _s.lastSync;
    return at == null
        ? 'Not synced yet'
        : 'Synced · ${relativeTime(at).toLowerCase()}';
  }

  Future<void> _test() async {
    if (_locked) return _toast('Connections are locked by Restrictions');
    try {
      _toast(await WebDav(_s).test());
    } on Object catch (e) {
      _toast('$e'.replaceFirst(RegExp(r'^\w*Exception: '), ''));
    }
  }

  Future<void> _syncNow() async {
    if (_locked) return _toast('Connections are locked by Restrictions');
    if (_s.method != SyncMethod.webDav) {
      return _toast(
        '${_s.method.title} sync isn\'t available yet: use a WebDAV folder',
      );
    }
    setState(() => _syncing = true);
    try {
      final r = await WebDav(_s).sync();
      if (!mounted) return;
      switch (r) {
        case SyncResult.uploaded:
          _toast('Library sent to the folder');
        case SyncResult.upToDate:
          _toast('Already up to date');
        case SyncResult.downloaded:
          _toast('Library updated from the folder');
          await reloadAfterRestore(context);
      }
    } on Object catch (e) {
      _toast(
        'Sync failed: ${'$e'.replaceFirst(RegExp(r'^\w*Exception: '), '')}',
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _s,
      builder: (context, _) => ReaderDialog(
        eyebrow: 'LIBRARY',
        title: 'Sync',
        width: 500,
        onClose: widget.onClose,
        children: [
          const SizedBox(height: 20),
          SyncStatus(
            status: _status,
            method: _s.method.title,
            syncing: _syncing,
            onSyncNow: _syncing ? () {} : _syncNow,
          ),
          _label('METHOD'),
          for (final m in SyncMethod.values) ...[
            SyncMethodCard(
              icon: m.icon,
              title: m.title,
              description: m.description,
              active: m == _s.method,
              onTap: () => _s.update(() => _s.method = m),
              details: switch (m) {
                SyncMethod.nearby => const NearbyDetails(),
                SyncMethod.webDav => WebDavDetails(settings: _s, onTest: _test),
                SyncMethod.iCloud => const ICloudDetails(),
              },
            ),
            const SizedBox(height: 8),
          ],
          SettingsGroup(
            title: 'WHAT SYNCS',
            rows: [
              SettingsRow(
                icon: TablerIcons.music,
                label: 'Score PDFs',
                toggle: _s.scores,
                onToggle: () => _s.update(() => _s.scores = !_s.scores),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Details, setlists, bookmarks, links and the Logbook always '
              'sync. Ink and reader settings stay on this device.',
              style: EncoreText.sans(size: 12, color: EncoreColors.white(0.45)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(text, style: EncoreText.label(color: EncoreColors.white(0.45))),
  );
}
