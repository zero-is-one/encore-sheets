import 'dart:io';

/// How to reach a session: its code and, when the leader's QR code gave
/// them, the addresses and port to go to directly, with no search.
class EnsembleInvite {
  const EnsembleInvite(this.code, {this.addresses = const [], this.port});

  final String code;
  final List<String> addresses;
  final int? port;

  bool get direct => addresses.isNotEmpty && port != null;

  /// The link a session's QR code holds:
  /// `encore://ensemble/K7QM?a=192.168.1.5,10.0.0.2&p=53123`, or only the
  /// code where there's no address.
  String get link => direct
      ? 'encore://ensemble/$code?a=${addresses.join(',')}&p=$port'
      : 'encore://ensemble/$code';

  /// The invite in a scanned or typed [text]: a link with or without
  /// addresses, or the bare code. Null if it's none of them.
  static EnsembleInvite? parse(String text) {
    final m = RegExp(
      r'^(?:encore://ensemble/)?([a-z0-9]{4})/?(?:\?(.*))?$',
      caseSensitive: false,
    ).firstMatch(text.trim());
    if (m == null) return null;
    final code = m[1]!.toUpperCase();
    final Map<String, String> query;
    try {
      query = Uri.splitQueryString((m[2] ?? '').toLowerCase());
    } on Object {
      return EnsembleInvite(code);
    }
    final port = int.tryParse(query['p'] ?? '');
    final addresses = [
      for (final a in (query['a'] ?? '').split(','))
        if (InternetAddress.tryParse(a) != null) a,
    ];
    if (port == null || port <= 0 || port > 65535 || addresses.isEmpty) {
      return EnsembleInvite(code);
    }
    return EnsembleInvite(code, addresses: addresses, port: port);
  }
}

/// This device's addresses on its networks (IPv4), Wi-Fi first: at most
/// four, to keep the QR code easy to scan.
Future<List<String>> lanAddresses() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    int rank(NetworkInterface i) {
      final n = i.name.toLowerCase();
      // en0 (Apple), wlan0 (Android), Wi-Fi (Windows), bridge100 and ap0
      // (a hotspot), then the rest.
      if (n.startsWith('en') || n.startsWith('wl') || n.startsWith('wi')) {
        return 0;
      }
      if (n.startsWith('bridge') || n.startsWith('ap')) return 1;
      // Mobile data and VPNs don't reach other tablets.
      if (RegExp(r'^(pdp_ip|rmnet|utun|tun|ipsec|ccmni)').hasMatch(n)) return 9;
      return 2;
    }

    interfaces.sort((a, b) => rank(a).compareTo(rank(b)));
    return [
      for (final i in interfaces)
        if (rank(i) < 9)
          for (final a in i.addresses) a.address,
    ].take(4).toList();
  } on Object {
    return const [];
  }
}
