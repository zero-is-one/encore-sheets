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
import 'sync_error.dart';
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

  String title(AppLocalizations l10n) => switch (this) {
    SyncMethod.nearby => l10n.syncMethodNearby,
    SyncMethod.webDav => l10n.syncMethodWebDav,
    SyncMethod.iCloud => l10n.syncMethodICloud,
  };

  String description(AppLocalizations l10n) => switch (this) {
    SyncMethod.nearby => l10n.syncMethodNearbyInfo,
    SyncMethod.webDav => l10n.syncMethodWebDavInfo,
    SyncMethod.iCloud => l10n.syncMethodICloudInfo,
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
    _nearby.onHostedSync = (r) => _toast(r.summary(context.l10n));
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
    final l10n = context.l10n;
    final at = _s.lastSync;
    return at == null
        ? l10n.syncNotSynced
        : l10n.syncSyncedAt(relativeTime(l10n, at).toLowerCase());
  }

  Future<void> _test() async {
    final l10n = context.l10n;
    if (_locked) return _toast(l10n.syncLocked);
    try {
      final created = await WebDav(_s).test();
      _toast(created ? l10n.syncConnectedFolderCreated : l10n.syncConnected);
    } on Object catch (e) {
      _toast(syncErrorText(l10n, e));
    }
  }

  Future<void> _host() async {
    final l10n = context.l10n;
    if (_locked) return _toast(l10n.syncLocked);
    try {
      await _nearby.host();
    } on Object catch (e) {
      _toast(l10n.syncCodeFailed(syncErrorText(l10n, e)));
    }
  }

  Future<void> _syncNow() async {
    final l10n = context.l10n;
    if (_locked) return _toast(l10n.syncLocked);
    if (_s.method == SyncMethod.iCloud) {
      return _toast(l10n.syncICloudUnavailable);
    }
    if (_s.method == SyncMethod.nearby) {
      if (_nearby.hosting) {
        return _toast(l10n.syncTypeCodeThere);
      }
      if (_nearby.typedCode.length != 6) {
        return _toast(l10n.syncNeedCode);
      }
    }
    setState(() => _syncing = true);
    try {
      final SyncReport r = _s.method == SyncMethod.nearby
          ? await _nearby.join(_nearby.typedCode)
          : await WebDav(_s).sync();
      _toast(r.summary(l10n));
    } on Object catch (e) {
      _toast(l10n.syncFailed(syncErrorText(l10n, e)));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([_s, _nearby]),
      builder: (context, _) => ReaderDialog(
        eyebrow: l10n.syncLibraryEyebrow,
        title: l10n.syncTitle,
        width: 500,
        onClose: widget.onClose,
        children: [
          const SizedBox(height: 20),
          SyncStatus(
            status: _status,
            method: _s.method.title(l10n),
            syncing: _syncing || _nearby.syncing,
            onSyncNow: _syncing ? () {} : _syncNow,
          ),
          _label(l10n.syncMethodHeader),
          for (final m in SyncMethod.values) ...[
            SyncMethodCard(
              icon: m.icon,
              title: m.title(l10n),
              description: m.description(l10n),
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
            title: l10n.syncWhatSyncs,
            rows: [
              SettingsRow(
                icon: TablerIcons.music,
                label: l10n.syncScorePdfs,
                toggle: _s.scores,
                onToggle: () => _s.update(() => _s.scores = !_s.scores),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              l10n.syncWhatSyncsNote,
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
