import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

/// This device's name as other devices show it (Ensemble, Nearby sync,
/// the sync folder): the name its owner gave it where the system shares
/// it (Android's Device name, the computer name), else its model.
/// `Platform.localHostname` alone is "localhost" on every Android tablet.
abstract final class DeviceName {
  static String? _name;

  /// The name; the host name until [load] has read the real one.
  static String get current => _name ?? _fallback();

  /// Reads the name. Call once at startup.
  static Future<void> load() async {
    try {
      final info = DeviceInfoPlugin();
      final String found;
      if (Platform.isAndroid) {
        final a = await info.androidInfo;
        found = _firstOf([a.name, _model(a.manufacturer, a.model)]);
      } else if (Platform.isIOS) {
        // iOS 16 and later give "iPad" without a special entitlement.
        final i = await info.iosInfo;
        found = _firstOf([i.name, i.utsname.machine]);
      } else if (Platform.isWindows) {
        found = (await info.windowsInfo).computerName;
      } else if (Platform.isMacOS) {
        found = (await info.macOsInfo).computerName;
      } else {
        found = '';
      }
      if (found.trim().isNotEmpty) _name = found.trim();
    } on Object {
      // Tests and unsupported hosts: the host name.
    }
  }

  static String _firstOf(List<String> names) =>
      names.firstWhere((n) => n.trim().isNotEmpty, orElse: () => '');

  /// "Samsung SM-X710" from a manufacturer and a model that may repeat it.
  static String _model(String maker, String model) {
    if (model.toLowerCase().startsWith(maker.toLowerCase())) return model;
    final m = maker.isEmpty ? '' : maker[0].toUpperCase() + maker.substring(1);
    return '$m $model'.trim();
  }

  static String _fallback() {
    try {
      final h = Platform.localHostname;
      return h.isEmpty || h == 'localhost' ? 'Device' : h;
    } on Object {
      return 'Device';
    }
  }
}
