import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens this app's page in the system settings, where a refused
/// permission can be allowed. False if it couldn't.
Future<bool> openAppSettings() async {
  try {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await launchUrl(Uri.parse('app-settings:'));
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await const MethodChannel(
            'encore/app_settings',
          ).invokeMethod<bool>('open') ??
          false;
    }
  } on Object {
    // No settings page to open.
  }
  return false;
}
