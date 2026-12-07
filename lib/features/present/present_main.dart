import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/l10n/l10n.dart';
import 'present_view.dart';

/// The second screen's own Flutter engine starts here (Android: PresentHost
/// runs it in a Presentation on the external display). It shows the pages
/// the reader sends; see [PresentView].
@pragma('vm:entry-point')
Future<void> presentMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  // It shares PDFium with the app's own engine: take turns (main.dart).
  Pdfrx.useProcessWidePdfiumGate = true;
  await pdfrxFlutterInitialize();
  // Shows no text of its own; follows the device's languages (this engine
  // does not get the app's language setting).
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveAppLocale,
      home: PresentView(),
    ),
  );
}
