import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dynamic_icon_plus/flutter_dynamic_icon_plus.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';

/// The home-screen icons Settings › More › App icon offers. [platformName]
/// names the Android activity-alias (AndroidManifest.xml) and the iOS
/// alternate icon set (ios/Runner/Assets.xcassets); the default is `null`
/// on iOS and the `.DEFAULT` alias on Android.
enum AppIconChoice {
  standard('Default', null, EncoreColors.ink, EncoreColors.amber),
  light('Light', 'IconLight', EncoreColors.paperWhite, EncoreColors.ink),
  amber('Amber', 'IconAmber', EncoreColors.amber, Colors.white);

  const AppIconChoice(
    this.label,
    this.platformName,
    this.background,
    this.mark,
  );

  final String label;
  final String? platformName;
  final Color background;
  final Color mark;

  /// The choice the platform reports: an iOS icon name, or an Android
  /// alias's class name (`com.….IconLight`). Anything else is the default.
  static AppIconChoice fromPlatform(String? name) {
    if (name == null) return standard;
    for (final c in values) {
      final n = c.platformName;
      if (n != null && (name == n || name.endsWith('.$n'))) return c;
    }
    return standard;
  }
}

/// Switches the launcher icon. Tests replace [instance] with a fake.
class AppIconSwitcher {
  static AppIconSwitcher instance = AppIconSwitcher();

  /// Only Android and iOS can change their home-screen icon.
  bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<AppIconChoice> current() async => AppIconChoice.fromPlatform(
    await FlutterDynamicIconPlus.alternateIconName,
  );

  /// On Android the new icon replaces the old one once the app leaves
  /// recents; iOS changes it straight away and says so in an alert.
  Future<void> set(AppIconChoice choice) =>
      FlutterDynamicIconPlus.setAlternateIconName(
        iconName:
            choice.platformName ?? (Platform.isAndroid ? 'DEFAULT' : null),
      );
}
