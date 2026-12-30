import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device_name.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../device/bluetooth_link.dart';
import '../device/connection.dart';
import '../device/device_host.dart';
import '../model/sync_options.dart';
import 'device_parts.dart';
import 'shores_view.dart';
import 'sync_prefs.dart';
import 'sync_prompter.dart';
import 'sync_texts.dart';

/// Hosting: start, wait for a device (Wi-Fi addresses shown for Connect
/// by IP; over Bluetooth, visible to others), accept it by its code, then
/// the two shores with the joined device on the right.
class HostView extends StatefulWidget {
  const HostView({required this.host, required this.prefs, super.key});

  final DeviceHost host;
  final SyncPrefs prefs;

  @override
  State<HostView> createState() => _HostViewState();
}

class _HostViewState extends State<HostView> {
  DeviceHost get _host => widget.host;
  StreamSubscription<ByteLink>? _bluetooth;
  bool _visible = false;

  /// Bluetooth is off, or the app may not use it.
  bool _refused = false;

  /// Counts starts and stops, so a start that was stopped goes no further.
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _host.options = () => SyncRules.effective(
      widget.prefs.options(SyncMode.device),
      SyncMode.device,
    );
  }

  @override
  void dispose() {
    unawaited(_bluetooth?.cancel());
    super.dispose();
  }

  bool get _overBluetooth =>
      BluetoothSync.supported &&
      widget.prefs.transport == DeviceTransport.bluetooth;

  Future<void> _start() async {
    final run = ++_run;
    await _host.start();
    if (!mounted || run != _run) return;
    if (_overBluetooth) await _listen();
  }

  /// Takes devices over Bluetooth, once it's on and allowed.
  Future<void> _listen() async {
    final run = _run;
    bool stopped() => !mounted || run != _run;
    if (_refused) setState(() => _refused = false);
    final ready = await BluetoothSync.ensureReady();
    if (stopped()) return;
    if (!ready) {
      setState(() => _refused = true);
      return;
    }
    _bluetooth = BluetoothSync.listen().listen(
      (link) => unawaited(_host.accept(link)),
      onError: (Object _) {},
    );
    final visible = await BluetoothSync.makeVisible();
    if (stopped()) return;
    setState(() => _visible = visible);
  }

  Future<void> _stop() async {
    _run++;
    await _bluetooth?.cancel();
    _bluetooth = null;
    _visible = false;
    _refused = false;
    await _host.stop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _host,
    builder: (context, _) {
      final l10n = context.l10n;
      if (_host.phase == HostPhase.connected && _host.session != null) {
        return ShoresView(
          session: _host.session!,
          mode: SyncMode.device,
          prefs: widget.prefs,
          otherIcon: TablerIcons.device_tablet,
          prompter: () => DialogPrompter(
            context,
            other: _host.session!.peer.name,
            onAsking: _host.asking,
          ),
          onAgain: () => unawaited(_host.finish()),
          onNothing: () => unawaited(_host.finish()),
        );
      }
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(PhoneScreen.either(context) ? 16 : 24),
            child: switch (_host.phase) {
              HostPhase.idle => _idle(l10n),
              HostPhase.waiting => _waiting(l10n),
              HostPhase.request => _request(l10n),
              HostPhase.connected => const SizedBox.shrink(),
            },
          ),
        ),
      );
    },
  );

  Widget _idle(AppLocalizations l10n) => SyncBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.syncHostTitle,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.syncHostIntro,
          style: EncoreText.sans(
            size: TextSize.body,
            color: EncoreColors.textSecondary,
          ),
        ),
        if (_host.failure case final f?) ...[
          const SizedBox(height: 10),
          Text(
            l10n.syncError(f),
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.rose,
            ),
          ),
        ],
        const SizedBox(height: 18),
        AmberButton(
          label: l10n.syncStartHosting,
          icon: TablerIcons.broadcast,
          height: 52,
          onTap: () => unawaited(_start()),
        ),
      ],
    ),
  );

  Widget _waiting(AppLocalizations l10n) => SyncBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: EncoreColors.emerald,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.syncHostingAs(DeviceName.current),
                style: EncoreText.sans(size: TextSize.subhead),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          l10n.syncWaitingForDevice,
          style: EncoreText.sans(
            size: TextSize.body,
            color: EncoreColors.textSecondary,
          ),
        ),
        if (_host.addresses.isNotEmpty) ...[
          const SizedBox(height: 10),
          SelectableText(
            l10n.syncHostAddress(
              _host.addresses.map((a) => '$a:${_host.port}').join(', '),
            ),
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
        ],
        if (_overBluetooth) ...[
          const SizedBox(height: 10),
          if (_refused)
            BluetoothOff(onRetry: () => unawaited(_listen()))
          else
            Text(
              _visible ? l10n.syncVisibleToOthers : l10n.syncNotVisible,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textTertiary,
              ),
            ),
        ],
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerRight,
          child: SoftButton(
            label: l10n.syncStopHosting,
            height: 48,
            onTap: () => unawaited(_stop()),
          ),
        ),
      ],
    ),
  );

  Widget _request(AppLocalizations l10n) {
    final r = _host.request!;
    return SyncBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.syncWantsToConnect(r.name),
            style: EncoreText.serif(size: TextSize.headline),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.syncCheckCode,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Center(child: PairingCode(r.code)),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            children: [
              SoftButton(
                label: l10n.syncRefuse,
                height: 48,
                onTap: () => _host.decide(ok: false),
              ),
              AmberButton(
                label: l10n.syncAccept,
                height: 48,
                onTap: () => _host.decide(ok: true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
