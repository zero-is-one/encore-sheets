import 'dart:io';

/// The one of a device's [addresses] to connect to: the first IPv4 one,
/// since the app listens on IPv4, else the first (null: none).
String? reachableAddress(List<String> addresses) =>
    addresses
        .where(
          (a) => InternetAddress.tryParse(a)?.type == InternetAddressType.IPv4,
        )
        .firstOrNull ??
    addresses.firstOrNull;
