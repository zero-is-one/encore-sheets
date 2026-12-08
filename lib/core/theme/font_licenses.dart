import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the licences of the bundled fonts (EB Garamond and Work Sans for
/// the app, and the Text tool's faces for notes) to the app's licence page.
void registerFontLicenses() {
  for (final (name, path) in const [
    ('EB Garamond', 'assets/fonts/ebgaramond/OFL.txt'),
    ('Work Sans', 'assets/fonts/worksans/OFL.txt'),
    ('Caveat', 'assets/fonts/notes/caveat/OFL.txt'),
    ('Patrick Hand', 'assets/fonts/notes/patrickhand/OFL.txt'),
    ('Kalam', 'assets/fonts/notes/kalam/OFL.txt'),
    ('Inter', 'assets/fonts/notes/inter/OFL.txt'),
    ('Roboto', 'assets/fonts/notes/roboto/OFL.txt'),
    ('Fraunces', 'assets/fonts/notes/fraunces/OFL.txt'),
    ('Lora', 'assets/fonts/notes/lora/OFL.txt'),
    ('Merriweather', 'assets/fonts/notes/merriweather/OFL.txt'),
    ('Roboto Mono', 'assets/fonts/notes/robotomono/OFL.txt'),
    ('Oswald', 'assets/fonts/notes/oswald/OFL.txt'),
  ]) {
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString(path);
      yield LicenseEntryWithLineBreaks([name], text);
    });
  }
}
