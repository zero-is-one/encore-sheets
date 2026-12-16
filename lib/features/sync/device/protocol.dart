/// Device sync on the wire. The joining device says `hello`; the host
/// answers with a pairing code both screens show (`pair`), and once its
/// owner taps Accept sends `accepted`. The host then does all the work:
/// it asks for the joiner's library (`snapshot`), fetches the files it
/// needs (`file`), and sends the joiner its changes (`apply`), which the
/// joiner makes, fetching files from the host in turn, and answers with the
/// fingerprints of what it has then. At the end the host has the joiner
/// remember what both have (`remember`), as it does itself. Meanwhile it
/// sends `event`, `progress` and `asking` messages for the joiner's
/// screen, and `done` at the end. Either side may send `cancel`.
abstract final class DeviceProtocol {
  /// Devices with different versions refuse each other ("update both
  /// apps"). 5: the joiner remembers the sync too. (Cloud folders have a
  /// version of their own, `Snapshot.version`.)
  static const version = 5;

  /// The Bonjour/mDNS service type hosts advertise.
  static const serviceType = '_encoresync._tcp';

  /// The TCP port hosts listen on (another is used if it's taken).
  static const port = 47323;

  /// Classic Bluetooth service id (RFCOMM).
  static const bluetoothUuid = '6f5a2c31-8a4e-4b6b-9d3e-2c1f0e7a9b54';
}

/// A host found nearby.
class NearbyHost {
  const NearbyHost({
    required this.name,
    required this.device,
    required this.address,
    required this.port,
    this.version = DeviceProtocol.version,
  });

  final String name;

  /// The host's permanent device id.
  final String device;

  /// IP address (Wi-Fi) or Bluetooth address.
  final String address;
  final int port;
  final int version;

  bool get compatible => version == DeviceProtocol.version;
}
