import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../reader/settings/app_prefs.dart';
import '../model/sync_options.dart';
import '../run/sync_session.dart';
import 'backup_panel.dart';
import 'cloud_panel.dart';
import 'device_panel.dart';
import 'device_parts.dart';
import 'shores_view.dart';
import 'sync_prefs.dart';

/// Sync (Tools › Sync): keep this library in step with another device on
/// the same network, a cloud folder, or a backup. Each mode keeps its own
/// options. While a connection or sync is under way the mode can't
/// change, and closing asks first.
class SyncCard extends StatefulWidget {
  const SyncCard({
    required this.onClose,
    this.onToast,
    this.onOpenBackup,
    this.prefs,
    super.key,
  });

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// Opens Tools › Backup (from Merge from a backup's link to Restore);
  /// the link is plain text when null.
  final VoidCallback? onOpenBackup;

  final SyncPrefs? prefs;

  /// Makes the card open at Merge from a backup (Backup › Restore's link
  /// to it). Call before showing the card.
  static void showMerge([SyncPrefs? prefs]) {
    final p = prefs ?? SyncPrefs.shared;
    if (p.mode != SyncMode.backup) p.update(() => p.mode = SyncMode.backup);
  }

  @override
  State<SyncCard> createState() => _SyncCardState();
}

class _SyncCardState extends State<SyncCard> {
  SyncPrefs get _prefs => widget.prefs ?? SyncPrefs.shared;
  bool _busy = false;

  bool get _locked => Restrictions.shared.locksTool(LockedTool.sync);

  Future<void> _close() async {
    if ((_busy || SyncSession.running.value) &&
        !await confirmCancelSync(context)) {
      return;
    }
    SyncSession.current?.cancel();
    widget.onClose();
  }

  /// Back, the title, the library and the modes: on an upright phone the
  /// modes fill a row of their own, and phones have short names for them.
  Widget _header(AppLocalizations l10n) {
    final libraryName = Library.shared.currentLibrary?.name;
    final upright = PhoneScreen.upright(context);
    final phone = PhoneScreen.either(context);
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: l10n.commonClose,
          onPressed: _close,
          icon: const Icon(TablerIcons.chevron_left),
        ),
        Text(l10n.syncTitle, style: EncoreText.serif(size: TextSize.display)),
        if (libraryName != null && libraryName.isNotEmpty) ...[
          const SizedBox(width: 12),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: EncoreColors.fillRaised,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                libraryName,
                maxLines: phone ? 1 : null,
                overflow: phone ? TextOverflow.ellipsis : null,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ],
    );
    final modes = Segments<SyncMode>(
      values: SyncMode.values,
      value: _prefs.mode,
      enabled: !_busy && !SyncSession.running.value,
      fill: phone,
      label: (m) => switch (m) {
        SyncMode.device =>
          phone ? l10n.syncModeDeviceShort : l10n.syncModeDevice,
        SyncMode.cloud => l10n.syncModeCloud,
        SyncMode.backup => phone ? l10n.backupTitle : l10n.syncModeMerge,
      },
      onChanged: (m) => _prefs.update(() => _prefs.mode = m),
    );
    if (upright) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [title, modes],
        ),
      );
    }
    if (phone) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(
          spacing: 14,
          children: [
            Expanded(child: title),
            Expanded(child: modes),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Wrap(
        spacing: 14,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [title, modes],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([_prefs, SyncSession.running]),
      builder: (context, _) => Material(
        color: EncoreColors.night,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(l10n),
              Divider(height: 1, color: EncoreColors.divider),
              Expanded(
                child: _locked
                    ? Center(
                        child: Text(
                          l10n.syncLocked,
                          style: EncoreText.sans(size: TextSize.subhead),
                        ),
                      )
                    : switch (_prefs.mode) {
                        SyncMode.device => DevicePanel(
                          prefs: _prefs,
                          onBusy: (b) {
                            if (b != _busy) setState(() => _busy = b);
                          },
                        ),
                        SyncMode.cloud => CloudPanel(prefs: _prefs),
                        SyncMode.backup => BackupPanel(
                          prefs: _prefs,
                          onReplace: SyncSession.running.value
                              ? null
                              : widget.onOpenBackup,
                        ),
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
