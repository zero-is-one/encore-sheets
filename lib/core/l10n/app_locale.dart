import 'dart:ui' show Locale;

/// The saved language value that follows the device's language.
const deviceLanguage = 'Device';

/// A language Settings › General › Language offers.
class AppLanguage {
  const AppLanguage(this.english, this.native, this.code);

  /// Its English name: the value saved in the preferences ('French').
  final String english;

  /// Its own name, shown in the list in every app language ('Français').
  final String native;

  /// Its language code, and ARB file `lib/l10n/app_<code>.arb`.
  final String code;

  Locale get locale => Locale(code);
}

/// The app's languages, in English alphabetical order. The one place that
/// maps saved names to locales.
const appLanguages = <AppLanguage>[
  AppLanguage('Arabic', 'العربية', 'ar'),
  AppLanguage('Catalan', 'Català', 'ca'),
  AppLanguage('Chinese', '中文', 'zh'),
  AppLanguage('Czech', 'Čeština', 'cs'),
  AppLanguage('Danish', 'Dansk', 'da'),
  AppLanguage('Dutch', 'Nederlands', 'nl'),
  AppLanguage('English', 'English', 'en'),
  AppLanguage('Finnish', 'Suomi', 'fi'),
  AppLanguage('French', 'Français', 'fr'),
  AppLanguage('German', 'Deutsch', 'de'),
  AppLanguage('Greek', 'Ελληνικά', 'el'),
  AppLanguage('Hebrew', 'עברית', 'he'),
  AppLanguage('Hungarian', 'Magyar', 'hu'),
  AppLanguage('Italian', 'Italiano', 'it'),
  AppLanguage('Japanese', '日本語', 'ja'),
  AppLanguage('Korean', '한국어', 'ko'),
  AppLanguage('Norwegian', 'Norsk', 'nb'),
  AppLanguage('Polish', 'Polski', 'pl'),
  AppLanguage('Portuguese', 'Português', 'pt'),
  AppLanguage('Romanian', 'Română', 'ro'),
  AppLanguage('Russian', 'Русский', 'ru'),
  AppLanguage('Spanish', 'Español', 'es'),
  AppLanguage('Swedish', 'Svenska', 'sv'),
  AppLanguage('Turkish', 'Türkçe', 'tr'),
  AppLanguage('Ukrainian', 'Українська', 'uk'),
];

/// The locale for a saved language: null for [deviceLanguage] (or an
/// unknown name), so the app follows the device.
Locale? localeForLanguage(String language) {
  for (final l in appLanguages) {
    if (l.english == language) return l.locale;
  }
  return null;
}

/// The app language for [locale] (by language code), if the app has it.
AppLanguage? languageForLocale(Locale locale) {
  final code = _canonicalCode(locale.languageCode);
  for (final l in appLanguages) {
    if (l.code == code) return l;
  }
  return null;
}

/// Picks the app locale for the device's [preferred] languages: the first
/// one the app has (by language code), else the first of [supported]
/// (English). For `MaterialApp.localeListResolutionCallback`.
Locale resolveAppLocale(List<Locale>? preferred, Iterable<Locale> supported) {
  for (final p in preferred ?? const <Locale>[]) {
    final code = _canonicalCode(p.languageCode);
    for (final s in supported) {
      if (s.languageCode == code) return s;
    }
  }
  return supported.first;
}

/// Older or alternative codes devices report: Norwegian ('no', Nynorsk
/// 'nn') uses Bokmål, and Hebrew is sometimes still 'iw'.
String _canonicalCode(String code) => switch (code) {
  'no' || 'nn' => 'nb',
  'iw' => 'he',
  _ => code,
};
