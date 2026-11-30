import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

export '../../l10n/app_localizations.dart';
export 'app_locale.dart';

/// `context.l10n.someKey`: the app's strings in the current language.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// The app's strings plus Material's own (date pickers, text selection…).
/// Use with `supportedLocales: AppLocalizations.supportedLocales` and
/// `localeListResolutionCallback: resolveAppLocale`.
///
/// The generated `AppLocalizations.localizationsDelegates` is not used: it
/// names `flutter/material`'s delegates, and the app draws with
/// `material_ui`.
const appLocalizationsDelegates = <LocalizationsDelegate<Object?>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
