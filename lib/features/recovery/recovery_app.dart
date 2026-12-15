import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/motion.dart';
import '../../core/storage/library_recovery.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/theme/high_contrast_scope.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/settings/general_settings.dart';
import 'recovery_screen.dart';

/// What runs instead of the app while the library doesn't open: the
/// recovery screen, in the app's language, theme and text size. None of
/// the app's services run, and nothing is saved.
class RecoveryApp extends StatelessWidget {
  const RecoveryApp({required this.failure, required this.onOpened, super.key});

  final LibraryFailure failure;

  /// The library is open: start the app.
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Encore Sheets',
    debugShowCheckedModeBanner: false,
    theme: buildEncoreTheme(),
    locale: localeForLanguage(appLanguage.value),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    localeListResolutionCallback: resolveAppLocale,
    home: RecoveryScreen(failure: failure, onOpened: onOpened),
    builder: (context, child) => MediaQuery(
      data: GeneralSettings.shared.applyTo(MediaQuery.of(context)),
      child: HighContrastScope(child: MotionScope(child: child!)),
    ),
  );
}
