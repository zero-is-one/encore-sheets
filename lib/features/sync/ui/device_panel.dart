import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../device/bluetooth_link.dart';
import '../device/device_host.dart';
import '../device/device_joiner.dart';
import '../model/sync_options.dart';
import 'device_parts.dart';
import 'host_view.dart';
import 'join_view.dart';
import 'sync_prefs.dart';

/// Sync with another device: host or join, over Wi-Fi or (Android)
/// Bluetooth. Only the host's options count; the joining device follows.
class DevicePanel extends StatefulWidget {
  const DevicePanel({required this.prefs, required this.onBusy, super.key});

  final SyncPrefs prefs;

  /// Hears whether a connection or sync is under way (the screen then
  /// keeps its controls still).
  final ValueChanged<bool> onBusy;

  @override
  State<DevicePanel> createState() => _DevicePanelState();
}

class _DevicePanelState extends State<DevicePanel> {
  final _host = DeviceHost();
  late final _joiner = DeviceJoiner(
    keepScreenOn: () => widget.prefs.options(SyncMode.device).keepScreenOn,
  );

  @override
  void initState() {
    super.initState();
    _host.addListener(_report);
    _joiner.addListener(_report);
  }

  bool get _busy =>
      _host.phase == HostPhase.connected && !_host.settled ||
      _host.phase == HostPhase.request ||
      _joiner.busy;

  void _report() {
    widget.onBusy(_busy);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _host
      ..removeListener(_report)
      ..dispose();
    _joiner
      ..removeListener(_report)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = widget.prefs;
    final locked = _busy || _host.phase == HostPhase.waiting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!(_host.phase == HostPhase.connected))
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Wrap(
              spacing: 16,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Segments<DeviceRole>(
                  values: DeviceRole.values,
                  value: p.role,
                  enabled: !locked,
                  label: (r) => r == DeviceRole.host
                      ? l10n.syncRoleHost
                      : l10n.syncRoleJoin,
                  onChanged: (r) => p.update(() => p.role = r),
                ),
                if (BluetoothSync.supported)
                  Segments<DeviceTransport>(
                    values: DeviceTransport.values,
                    value: p.transport,
                    enabled: !locked,
                    label: (t) => t == DeviceTransport.wifi
                        ? l10n.syncWifi
                        : l10n.syncBluetooth,
                    onChanged: (t) {
                      p.update(() => p.transport = t);
                      if (_host.phase == HostPhase.waiting) {
                        unawaited(_host.stop());
                      }
                    },
                  ),
              ],
            ),
          ),
        Expanded(
          child: p.role == DeviceRole.host
              ? HostView(host: _host, prefs: p)
              : JoinView(joiner: _joiner, prefs: p),
        ),
      ],
    );
  }
}
