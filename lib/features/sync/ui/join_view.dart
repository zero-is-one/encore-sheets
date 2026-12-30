import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../import/cloud/widgets/cloud_dialog.dart';
import '../device/bluetooth_link.dart';
import '../device/device_joiner.dart';
import '../device/protocol.dart';
import 'device_parts.dart';
import 'shores_view.dart';
import 'status_log.dart';
import 'sync_prefs.dart';
import 'sync_texts.dart';

/// Joining: hosts found nearby (or Connect by IP), the pairing code, then
/// the host's sync followed here: its progress and log, and what it's
/// asking its owner about.
class JoinView extends StatefulWidget {
  const JoinView({required this.joiner, required this.prefs, super.key});

  final DeviceJoiner joiner;
  final SyncPrefs prefs;

  @override
  State<JoinView> createState() => _JoinViewState();
}

class _JoinViewState extends State<JoinView> {
  DeviceJoiner get _j => widget.joiner;
  StreamSubscription<List<NearbyHost>>? _scan;
  List<NearbyHost> _bluetoothHosts = const [];

  /// Asking for the Bluetooth permission.
  bool _asking = false;

  /// Bluetooth is off, or the app may not use it: not asked for again until
  /// the user says so.
  bool _refused = false;

  bool get _overBluetooth =>
      BluetoothSync.supported &&
      widget.prefs.transport == DeviceTransport.bluetooth;

  @override
  void initState() {
    super.initState();
    _j.addListener(_joinerChanged);
    _look();
  }

  @override
  void didUpdateWidget(JoinView old) {
    super.didUpdateWidget(old);
    if (!identical(old.joiner, _j)) {
      old.joiner.removeListener(_joinerChanged);
      _j.addListener(_joinerChanged);
    }
    _look();
  }

  void _joinerChanged() {
    if (_overBluetooth) _look();
  }

  void _look() {
    if (_overBluetooth) {
      unawaited(_j.stopSearching());
      // Looking slows a Bluetooth connection down, and may break it: only
      // while the list shows.
      if (_j.phase != JoinPhase.idle) {
        unawaited(_scan?.cancel());
        _scan = null;
        return;
      }
      if (_scan != null || _asking || _refused) return;
      _asking = true;
      unawaited(() async {
        final ready = await BluetoothSync.ensureReady();
        _asking = false;
        // Closed, or switched to Wi-Fi, while asking.
        if (!mounted || !_overBluetooth) return;
        if (!ready) {
          setState(() => _refused = true);
          return;
        }
        if (_j.phase != JoinPhase.idle) return;
        _scan = BluetoothSync.scan().listen(
          (h) => setState(() => _bluetoothHosts = h),
          onError: (Object _) {},
        );
      }());
    } else {
      unawaited(_scan?.cancel());
      _scan = null;
      _refused = false;
      _j.search();
    }
  }

  @override
  void dispose() {
    _j.removeListener(_joinerChanged);
    unawaited(_scan?.cancel());
    unawaited(_j.stopSearching());
    super.dispose();
  }

  Future<void> _connect(NearbyHost h) => _overBluetooth
      ? _j.connect(() => BluetoothSync.connect(h.address))
      : _j.connectTo(h);

  Future<void> _byAddress() async {
    final typed = await showCloudDialog<String>(
      context,
      child: _AddressForm(initial: widget.prefs.lastAddress),
    );
    if (typed == null) return;
    widget.prefs.update(() => widget.prefs.lastAddress = typed);
    final parts = typed.split(':');
    final port = parts.length > 1 ? int.tryParse(parts[1]) : null;
    await _j.connectAddress(parts.first, port ?? DeviceProtocol.port);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _j,
    builder: (context, _) {
      final l10n = context.l10n;
      if (_j.phase case JoinPhase.syncing || JoinPhase.done) {
        return _following(l10n);
      }
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(PhoneScreen.either(context) ? 16 : 24),
            child: switch (_j.phase) {
              JoinPhase.connecting => SyncBox(
                child: Row(
                  children: [
                    const CircularProgressIndicator(color: EncoreColors.amber),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        l10n.syncConnecting,
                        style: EncoreText.sans(size: TextSize.subhead),
                      ),
                    ),
                  ],
                ),
              ),
              JoinPhase.pairing => _pairing(l10n),
              JoinPhase.failed => _failed(l10n),
              _ => _hosts(l10n),
            },
          ),
        ),
      );
    },
  );

  Widget _hosts(AppLocalizations l10n) {
    final hosts = _overBluetooth ? _bluetoothHosts : _j.hosts;
    return SyncBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.syncJoinTitle,
            style: EncoreText.serif(size: TextSize.headline),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.syncJoinIntro,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          if (_refused)
            BluetoothOff(
              onRetry: () {
                setState(() => _refused = false);
                _look();
              },
            )
          else
            Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: EncoreColors.amber,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.syncSearching,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 8),
          for (final h in hosts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(TablerIcons.device_tablet),
              title: Text(
                h.name,
                style: EncoreText.sans(size: TextSize.subhead),
              ),
              subtitle: h.compatible
                  ? null
                  : Text(
                      l10n.syncErrVersion,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.rose,
                      ),
                    ),
              trailing: SoftButton(
                label: l10n.syncConnect,
                height: 44,
                onTap: () => unawaited(_connect(h)),
              ),
            ),
          if (!_overBluetooth) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => unawaited(_byAddress()),
                icon: const Icon(TablerIcons.network, size: 18),
                label: Text(l10n.syncConnectByIp),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pairing(AppLocalizations l10n) => SyncBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.syncPairingWith(_j.hostName),
          style: EncoreText.serif(size: TextSize.headline),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.syncPairingHint(_j.hostName),
          style: EncoreText.sans(
            size: TextSize.body,
            color: EncoreColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        Center(child: PairingCode(_j.code)),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerRight,
          child: SoftButton(
            label: l10n.commonCancel,
            height: 48,
            onTap: () => unawaited(_j.cancel()),
          ),
        ),
      ],
    ),
  );

  Widget _failed(AppLocalizations l10n) => SyncBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.syncFailedTitle,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        const SizedBox(height: 8),
        Text(
          _j.failure == null ? '' : l10n.syncError(_j.failure!),
          style: EncoreText.sans(size: TextSize.body, color: EncoreColors.rose),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerRight,
          child: SoftButton(label: l10n.syncBack, height: 48, onTap: _j.reset),
        ),
      ],
    ),
  );

  Widget _following(AppLocalizations l10n) {
    final done = _j.phase == JoinPhase.done;
    // Sideways on a phone the button goes beside the title, so the log has
    // the height.
    final sideways = PhoneScreen.sideways(context);
    final title = Text(
      done ? l10n.syncDoneWith(_j.hostName) : l10n.syncFollowing(_j.hostName),
      maxLines: sideways ? 1 : null,
      overflow: sideways ? TextOverflow.ellipsis : null,
      style: EncoreText.serif(
        size: sideways ? TextSize.headline : TextSize.display,
      ),
    );
    final button = done
        ? AmberButton(label: l10n.syncBack, height: 48, onTap: _j.reset)
        : SoftButton(
            label: l10n.commonCancel,
            height: 48,
            onTap: () async {
              if (await confirmCancelSync(context)) {
                unawaited(_j.cancel());
              }
            },
          );
    return Padding(
      padding: sideways
          ? const EdgeInsets.fromLTRB(16, 8, 16, 8)
          : const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sideways)
            Row(
              spacing: 12,
              children: [
                Expanded(child: title),
                button,
              ],
            )
          else
            title,
          if (_j.asking case final title? when !done) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1A10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF4A3B16)),
              ),
              child: Text(
                l10n.syncHostAsking(_j.hostName, title),
                style: EncoreText.sans(size: TextSize.body),
              ),
            ),
          ],
          SizedBox(height: sideways ? 8 : 14),
          Expanded(
            child: StatusLog(
              events: _j.log,
              progress: _j.progress,
              other: _j.hostName,
            ),
          ),
          if (!sideways) ...[
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: button),
          ],
        ],
      ),
    );
  }
}

/// Connect by IP: the host's address (and port, if not the usual one).
class _AddressForm extends StatefulWidget {
  const _AddressForm({required this.initial});

  final String initial;

  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  late final _c = TextEditingController(text: widget.initial);

  static final _valid = RegExp(
    r'^(25[0-5]|2[0-4]\d|1?\d?\d)(\.(25[0-5]|2[0-4]\d|1?\d?\d)){3}(:\d{1,5})?$',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ok = _valid.hasMatch(_c.text.trim());
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudDialogTitle(l10n.syncConnectByIp),
        const SizedBox(height: 12),
        TextField(
          controller: _c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.:]')),
          ],
          decoration: InputDecoration(
            labelText: l10n.syncAddressLabel,
            hintText: '192.168.1.24',
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (v) {
            if (ok) Navigator.of(context).pop(v.trim());
          },
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: AmberButton(
            label: l10n.syncConnect,
            height: 48,
            onTap: ok ? () => Navigator.of(context).pop(_c.text.trim()) : null,
          ),
        ),
      ],
    );
  }
}
