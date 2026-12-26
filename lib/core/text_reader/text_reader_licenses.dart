import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds what the Android app reads printed text with to its licence page
/// (the other systems have that themselves).
void registerTextReaderLicenses() {
  if (!Platform.isAndroid) return;
  for (final (name, file) in const [
    ('Tesseract', 'tesseract'),
    ('Leptonica', 'leptonica'),
    ('libpng', 'libpng'),
    ('libjpeg', 'libjpeg'),
  ]) {
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString('assets/licenses/$file.txt');
      yield LicenseEntryWithLineBreaks([name], text);
    });
  }
}
