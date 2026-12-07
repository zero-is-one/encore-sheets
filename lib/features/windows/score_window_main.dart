import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/build_info.dart';
import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/storage/app_storage.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/build_badge.dart';
import '../../core/window_mode.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/settings/general_settings.dart';
import '../reader/settings/prefs_store.dart';
import 'score_window_home.dart';
import 'score_window_host.dart';

/// A score window's own Flutter engine starts here (`scoreWindowMain` in
/// main.dart), with the score's uid and page as [args]. It reads the same
/// library folder as the main app but saves nothing ([AppStorage.readOnly]),
/// and none of the main app's services run in it (MIDI, the assistant
/// server, Present, backups, deep links).
Future<void> runScoreWindow(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  WindowMode.scoreWindow = true;
  AppStorage.readOnly = true;
  // Several engines share PDFium in this process: take turns.
  Pdfrx.useProcessWidePdfiumGate = true;
  await pdfrxFlutterInitialize();
  await AppStorage.init();
  await BuildInfo.load();
  await Library.load();
  PrefsStore.load();
  ScoreWindowHost.start();
  final start = parseScoreWindowArgs(args);
  runApp(ScoreWindowApp(uid: start.uid, page: start.page));
}

/// A score window's app: the reader on one score (see [ScoreWindowHome]),
/// in the app's language, theme and text size.
class ScoreWindowApp extends StatelessWidget {
  const ScoreWindowApp({required this.uid, this.page, super.key});

  final String? uid;
  final int? page;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: ScoreWindowHost.released,
    // Closing: nothing shows, so the reader and its PDFs go.
    builder: (context, released, _) =>
        released ? const ColoredBox(color: Color(0xFF000000)) : _app(),
  );

  Widget _app() => ValueListenableBuilder(
    valueListenable: appLanguage,
    builder: (context, language, _) => MaterialApp(
      title: 'Encore Sheets',
      debugShowCheckedModeBanner: false,
      theme: buildEncoreTheme(),
      locale: localeForLanguage(language),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveAppLocale,
      home: ScoreWindowHome(uid: uid, page: page),
      builder: (context, child) => BuildBadge(
        child: ListenableBuilder(
          listenable: GeneralSettings.shared,
          builder: (context, _) {
            final media = MediaQuery.of(context);
            return GeneralSettings.shared.largeText
                ? MediaQuery(
                    data: media.copyWith(
                      textScaler: TextScaler.linear(
                        media.textScaler.scale(1) * 1.15,
                      ),
                    ),
                    child: child!,
                  )
                : child!;
          },
        ),
      ),
    ),
  );
}
