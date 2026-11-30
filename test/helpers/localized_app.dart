import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// A [MaterialApp] with the app's localizations, in English unless
/// [locale] says otherwise. Tests find widgets by their English text.
class LocalizedApp extends StatelessWidget {
  const LocalizedApp({
    this.home,
    this.navigatorKey,
    this.builder,
    this.theme,
    this.locale = const Locale('en'),
    super.key,
  });

  final Widget? home;
  final GlobalKey<NavigatorState>? navigatorKey;
  final TransitionBuilder? builder;
  final ThemeData? theme;

  /// Null follows the (test) device's locales, as 'Device' does in the app.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: home,
      navigatorKey: navigatorKey,
      builder: builder,
      theme: theme,
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveAppLocale,
    );
  }
}
