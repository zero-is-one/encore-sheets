import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/relative_time.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/settings/settings_rows.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'nearby/nearby_sync.dart';
import 'sync_run.dart';
import 'sync_settings.dart';
import 'webdav.dart';
import 'widgets/method_details.dart';
import 'widgets/nearby_details.dart';
import 'widgets/sync_method_card.dart';
import 'widgets/sync_status.dart';

export 'sync_settings.dart' show SyncMethod;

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
    SyncMethod.nearby => 'Straight to another device on the same Wi-Fi',
    SyncMethod.webDav => 'Your own server or Nextcloud folder',
    SyncMethod.iCloud => 'Not available yet',
  };
}

/// Sync (tap the sync status in Tools): last sync and Sync now, the method
/// cards, and what syncs. Sync merges score by score: edits to different
/// items are all kept, and when both devices changed the same one the
/// newer wins; a deletion moves the item to the Trash on the other device
/// too. A snapshot is kept before anything changes here.
class SyncCard extends StatefulWidget {
  const SyncCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  @override
  State<SyncCard> createState() => _SyncCardState();
}

class _SyncCardState extends State<SyncCard> {
  final _s = SyncSettings.shared;
  final _nearby = NearbySync.shared;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _nearby.onHostedSync = (r) => _toast(r.summary);
  }

  @override
  void dispose() {
    _nearby.onHostedSync = null;
    // A shown code lasts while the card is open.
    unawaited(_nearby.stop());
    super.dispose();
  }

  void _toast(String message) => widget.onToast?.call(message);

  bool get _locked => Restrictions.shared.locks(Restriction.connections);

  String get _status {
    final at = _s.lastSync;
    return at == null
        ? 'Not synced yet'
        : 'Synced · ${relativeTime(context.l10n, at).toLowerCase()}';
  }

  static String _plain(Object e) =>
      '$e'.replaceFirst(RegExp(r'^\w*Exception: '), '');

  Future<void> _test() async {
    if (_locked) return _toast('Connections are locked by Restrictions');
    try {
      _toast(await WebDav(_s).test());
    } on Object catch (e) {
      _toast(_plain(e));
    }
  }

  Future<void> _host() async {
    if (_locked) return _toast('Connections are locked by Restrictions');
    try {
      await _nearby.host();
    } on Object catch (e) {
      _toast('Could not show a code: ${_plain(e)}');
    }
  }

  Future<void> _syncNow() async {
    if (_locked) return _toast('Connections are locked by Restrictions');
    if (_s.method == SyncMethod.iCloud) {
      return _toast(
        'iCloud Drive sync isn\'t available yet: use Nearby device or a '
        'WebDAV folder',
      );
    }
    if (_s.method == SyncMethod.nearby) {
      if (_nearby.hosting) {
        return _toast('Type the code on the other device to sync');
      }
      if (_nearby.typedCode.length != 6) {
        return _toast(
          'Type the code shown on the other device, or show a code here',
        );
      }
    }
    setState(() => _syncing = true);
    try {
      final SyncReport r = _s.method == SyncMethod.nearby
          ? await _nearby.join(_nearby.typedCode)
          : await WebDav(_s).sync();
      _toast(r.summary);
    } on Object catch (e) {
      _toast('Sync failed: ${_plain(e)}');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_s, _nearby]),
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
            syncing: _syncing || _nearby.syncing,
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
                SyncMethod.nearby => NearbyDetails(
                  onHost: _host,
                  onJoin: _syncNow,
                ),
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
                label: 'Score PDFs to the folder',
                toggle: _s.scores,
                onToggle: () => _s.update(() => _s.scores = !_s.scores),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Score details, setlists, bookmarks and links sync, and a '
              'score deleted on one device goes to the Trash on the other. '
              'Ink, recordings, MIDI, the Logbook and reader settings stay '
              'on each device. Without score PDFs, new scores don\'t reach '
              'other devices through the folder.',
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
