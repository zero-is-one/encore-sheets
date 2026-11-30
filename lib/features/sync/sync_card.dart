import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/settings/settings_rows.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'widgets/method_details.dart';
import 'widgets/sync_method_card.dart';
import 'widgets/sync_status.dart';

/// Ways to sync, in the order the card lists them.
enum SyncMethod {
  nearby(
    TablerIcons.devices,
    'Nearby device',
    'Straight to a paired tablet or Mac on the same network',
  ),
  webDav(
    TablerIcons.server,
    'WebDAV folder',
    'Your own server or Nextcloud folder',
  ),
  iCloud(TablerIcons.brand_apple, 'iCloud Drive', 'iPad and Mac only');

  const SyncMethod(this.icon, this.title, this.description);

  final IconData icon;
  final String title;
  final String description;
}

/// Sync (tap the sync status in Tools): last sync and Sync now, the method
/// cards, and what syncs. Look and feel only: nothing is connected.
class SyncCard extends StatefulWidget {
  const SyncCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// How long the fake sync spins.
  static const syncTime = Duration(milliseconds: 1500);

  @override
  State<SyncCard> createState() => _SyncCardState();
}

class _SyncCardState extends State<SyncCard> {
  String _status = 'Synced · 2 min ago';
  bool _syncing = false;
  Timer? _timer;
  SyncMethod _method = SyncMethod.nearby;
  final _what = {'Scores': true, 'Metadata': true, 'Setlists': true};

  static const _icons = {
    'Scores': TablerIcons.music,
    'Metadata': TablerIcons.tag,
    'Setlists': TablerIcons.list_numbers,
  };

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _syncNow() {
    setState(() => _syncing = true);
    _timer = Timer(SyncCard.syncTime, () {
      setState(() {
        _syncing = false;
        _status = 'Synced · just now';
      });
    });
  }

  void _toast(String message) => widget.onToast?.call(message);

  @override
  Widget build(BuildContext context) {
    return ReaderDialog(
      eyebrow: 'LIBRARY',
      title: 'Sync',
      width: 500,
      onClose: widget.onClose,
      children: [
        const SizedBox(height: 20),
        SyncStatus(
          status: _status,
          method: _method.title,
          syncing: _syncing,
          onSyncNow: _syncNow,
        ),
        _label('METHOD'),
        for (final m in SyncMethod.values) ...[
          SyncMethodCard(
            icon: m.icon,
            title: m.title,
            description: m.description,
            active: m == _method,
            onTap: () => setState(() => _method = m),
            details: switch (m) {
              SyncMethod.nearby => const NearbyDetails(),
              SyncMethod.webDav => WebDavDetails(
                onTest: () => _toast("WebDAV isn't connected yet"),
              ),
              SyncMethod.iCloud => const ICloudDetails(),
            },
          ),
          const SizedBox(height: 8),
        ],
        SettingsGroup(
          title: 'WHAT SYNCS',
          rows: [
            for (final MapEntry(key: name, value: on) in _what.entries)
              SettingsRow(
                icon: _icons[name]!,
                label: name,
                toggle: on,
                onToggle: () => setState(() => _what[name] = !on),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Ink, page notes and reader settings stay on this device.',
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.45)),
          ),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(text, style: EncoreText.label(color: EncoreColors.white(0.45))),
  );
}
