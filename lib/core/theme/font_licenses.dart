import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the licences of the bundled UI fonts (EB Garamond, Work Sans) to
/// the app's licence page.
void registerFontLicenses() {
  for (final (name, path) in const [
    ('EB Garamond', 'assets/fonts/ebgaramond/OFL.txt'),
    ('Work Sans', 'assets/fonts/worksans/OFL.txt'),
  ]) {
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString(path);
      yield LicenseEntryWithLineBreaks([name], text);
    });
  }
}
