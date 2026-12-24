import 'dart:async';

import 'package:bonsoir/bonsoir.dart';

import '../../../core/net/reachable_address.dart';
import 'protocol.dart';

/// Announces this device as a sync host on the local network (Bonjour /
/// mDNS), and finds others doing so.
abstract final class HostDiscovery {
  /// Starts announcing a host called [name] listening on [port]. Returns
  /// a function that stops it.
  static Future<Future<void> Function()> announce({
    required String name,
    required String device,
    required int port,
  }) async {
    final broadcast = BonsoirBroadcast(
      service: BonsoirService(
        name: name,
        type: DeviceProtocol.serviceType,
        port: port,
        attributes: {
          'device': device,
          'v': '${DeviceProtocol.version}',
          'name': name,
        },
      ),
    );
    await broadcast.initialize();
    await broadcast.start();
    return broadcast.stop;
  }

  /// Hosts found nearby, as the list changes. Cancelling the subscription
  /// stops looking.
  static Stream<List<NearbyHost>> find() {
    late BonsoirDiscovery discovery;
    final found = <String, NearbyHost>{};
    // Closed when the listener cancels.
    // ignore: close_sinks
    late StreamController<List<NearbyHost>> out;
    StreamSubscription<BonsoirDiscoveryEvent>? sub;
    out = StreamController<List<NearbyHost>>(
      onListen: () async {
        discovery = BonsoirDiscovery(type: DeviceProtocol.serviceType);
        try {
          await discovery.initialize();
          sub = discovery.eventStream?.listen((e) {
            switch (e) {
              case BonsoirDiscoveryServiceFoundEvent(:final service):
                service.resolve(discovery.serviceResolver);
              case BonsoirDiscoveryServiceResolvedEvent(:final service) ||
                  BonsoirDiscoveryServiceUpdatedEvent(:final service):
                final address = reachableAddress(service.hostAddresses);
                if (address == null) return;
                final a = service.attributes;
                found[service.name] = NearbyHost(
                  name: a['name'] ?? service.name,
                  device: a['device'] ?? service.name,
                  address: address,
                  port: service.port,
                  version: int.tryParse(a['v'] ?? '') ?? 0,
                );
                out.add([...found.values]);
              case BonsoirDiscoveryServiceLostEvent(:final service):
                found.remove(service.name);
                out.add([...found.values]);
              default:
                break;
            }
          });
          await discovery.start();
        } on Object catch (e) {
          out.addError(e);
        }
      },
      onCancel: () async {
        await sub?.cancel();
        try {
          await discovery.stop();
        } on Object {
          // Never started.
        }
      },
    );
    return out.stream;
  }
}
