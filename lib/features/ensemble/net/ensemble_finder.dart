import 'dart:async';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';

import '../../../core/net/lan_beacon.dart';
import '../../../core/net/reachable_address.dart';

/// Where a session may be: an address and port to say hello to.
typedef EnsembleSpot = ({String address, int port});

/// Announces a session on the local network and finds one by its code,
/// two ways at once: Bonjour, which iPads allow an app to use, and a UDP
/// broadcast, which older versions of the app answer.
///
/// The broadcast asks for the code; Bonjour lists every session without
/// saying whose code is whose (the code lets players fetch the scores), so
/// what's found is only somewhere to try: the leader there answers the
/// code or refuses it.
class EnsembleFinder {
  const EnsembleFinder({this.broadcast = true, this.bonjour = true});

  final bool broadcast;
  final bool bonjour;

  static const port = 47321;
  static const prefix = 'ENCORE';
  static const serviceType = '_encoreplay._tcp';

  /// Starts announcing the session [code] on TCP [tcpPort]; returns what
  /// stops it. Where neither way works, the QR code still does.
  Future<Future<void> Function()> announce({
    required String code,
    required int tcpPort,
    required String name,
  }) async {
    LanBeacon? beacon;
    BonsoirBroadcast? service;
    if (broadcast) {
      try {
        beacon = await LanBeacon.answer(
          port: port,
          prefix: prefix,
          code: code,
          payload: '$tcpPort',
        );
      } on Object {
        // The port is taken, or broadcasts aren't allowed.
      }
    }
    if (bonjour) {
      try {
        final b = BonsoirBroadcast(
          service: BonsoirService(
            // Devices can share a name ("iPad"): the port tells them apart.
            name: '$name $tcpPort',
            type: serviceType,
            port: tcpPort,
          ),
        );
        await b.initialize();
        await b.start();
        service = b;
      } on Object {
        // No Bonjour here (tests, a blocked network).
      }
    }
    return () async {
      beacon?.close();
      try {
        await service?.stop();
      } on Object {
        // Already gone.
      }
    };
  }

  /// Places the session [code] may be, as they're found, for up to
  /// [within]. Cancelling the subscription stops looking.
  Stream<EnsembleSpot> find(String code, {required Duration within}) {
    late final StreamController<EnsembleSpot> out;
    final seen = <EnsembleSpot>{};
    void add(String address, int port) {
      final spot = (address: address, port: port);
      if (!out.isClosed && seen.add(spot)) out.add(spot);
    }

    Timer? end;
    BonsoirDiscovery? discovery;
    StreamSubscription<BonsoirDiscoveryEvent>? sub;
    var stopped = false;

    Future<void> stop() async {
      stopped = true;
      end?.cancel();
      await sub?.cancel();
      try {
        await discovery?.stop();
      } on Object {
        // Never started.
      }
    }

    Future<void> browse() async {
      try {
        final d = BonsoirDiscovery(type: serviceType);
        await d.initialize();
        if (stopped) return;
        discovery = d;
        sub = d.eventStream?.listen((e) {
          switch (e) {
            case BonsoirDiscoveryServiceFoundEvent(:final service):
              service.resolve(d.serviceResolver);
            case BonsoirDiscoveryServiceResolvedEvent(:final service) ||
                BonsoirDiscoveryServiceUpdatedEvent(:final service):
              if (reachableAddress(service.hostAddresses) case final a?) {
                add(a, service.port);
              }
            default:
              break;
          }
        });
        await d.start();
        if (stopped) await d.stop();
      } on Object {
        // No Bonjour here.
      }
    }

    Future<void> ask() async {
      final until = DateTime.now().add(within);
      while (!stopped && DateTime.now().isBefore(until)) {
        try {
          final found = await LanBeacon.find(
            port: port,
            prefix: prefix,
            code: code,
            tries: 2,
          );
          final tcp = int.tryParse(found?.$2 ?? '');
          if (found != null && tcp != null) {
            add(found.$1.address, tcp);
            return;
          }
        } on SocketException {
          // No network this moment: try again.
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
    }

    out = StreamController<EnsembleSpot>(
      onListen: () {
        end = Timer(within, () => unawaited(out.close()));
        if (broadcast) unawaited(ask());
        if (bonjour) unawaited(browse());
      },
      onCancel: stop,
    );
    return out.stream;
  }
}
