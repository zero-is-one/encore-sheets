import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/l10n/l10n.dart';
import 'core/motion.dart';
import 'core/sample_data/sample_library.dart';
import 'core/storage/app_storage.dart';
import 'core/theme/encore_theme.dart';
import 'core/theme/high_contrast_scope.dart';
import 'core/unsaved_work.dart';
import 'core/widgets/build_badge.dart';
import 'core/widgets/close_unsaved.dart';
import 'core/widgets/edit_hold_frame.dart';
import 'core/widgets/save_warning.dart';
import 'features/ai/ai_host.dart';
import 'features/backup/widgets/free_up_space.dart';
import 'features/ensemble/ensemble_session.dart';
import 'features/import/incoming/incoming_drop_overlay.dart';
import 'features/import/incoming/incoming_imports.dart';
import 'features/library/empty_library_screen.dart';
import 'features/links/deep_links.dart';
import 'features/reader/marks/score_marks.dart';
import 'features/reader/reader_models.dart';
import 'features/reader/reader_screen.dart';
import 'features/reader/settings/app_prefs.dart';
import 'features/reader/settings/general_settings.dart';
import 'features/report/problem_messages.dart';

class EncoreApp extends StatefulWidget {
  const EncoreApp({super.key});

  @override
  State<EncoreApp> createState() => _EncoreAppState();
}

class _EncoreAppState extends State<EncoreApp> {
  final _navigator = GlobalKey<NavigatorState>();

  // encore:// links, the home screen widget's too.
  late final _links = DeepLinks(_navigator)..start();

  // Files opened with, shared to or dropped on the app.
  late final _incoming = IncomingImports(_navigator)..start();

  // Pending saves are written when the app goes to the background.
  late final _lifecycle = AppLifecycleListener(
    onPause: _save,
    onHide: _save,
    onDetach: _save,
    // Playing together: the connection may have died while the app was away.
    onResume: Ensemble.shared.resumed,
  );

  static void _save() {
    // What waits for a sync that's writing is saved after it.
    unawaited(ScoreMarks.saveWaiting()?.then((_) => AppStorage.flush()));
    unawaited(AppStorage.flush());
  }

  // Picked once: a language switch must not swap the open screen.
  late final Widget _home = homeScreen();

  @override
  void initState() {
    super.initState();
    EncoreText.useBundledFonts();
    UnsavedWork.onNotSaved = () =>
        askCloseUnsaved(_navigator.currentState?.overlay);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => offerUnseenProblem(_navigator.currentState?.overlay),
    );
  }

  @override
  void dispose() {
    UnsavedWork.onNotSaved = null;
    _lifecycle.dispose();
    _links.dispose();
    _incoming.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _lifecycle;
    _links;
    _incoming;
    // Settings › General › Language: switching rebuilds the app in place.
    return ValueListenableBuilder(
      valueListenable: appLanguage,
      builder: (context, language, _) => _app(localeForLanguage(language)),
    );
  }

  Widget _app(Locale? locale) {
    return MaterialApp(
      title: 'Encore Sheets',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      theme: buildEncoreTheme(),
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveAppLocale,
      home: _home,
      // Settings › Accessibility: Larger text scales the whole interface;
      // Higher contrast brightens quiet text and lines.
      // AiHost: the assistant server's lifecycle and activity notes.
      // BuildBadge: which build this is, in debug and profile builds.
      // The boundary: a follower being watched sends its screen from it.
      builder: (context, child) => RepaintBoundary(
        key: Ensemble.screenKey,
        child: BuildBadge(
          child: AiHost(
            child: ListenableBuilder(
              listenable: GeneralSettings.shared,
              // Always the same wrapper, so switching it changes only the
              // text scale or contrast instead of building the whole app
              // afresh.
              builder: (context, _) => MediaQuery(
                data: GeneralSettings.shared.applyTo(MediaQuery.of(context)),
                child: HighContrastScope(
                  child: MotionScope(
                    // Changes that couldn't be saved, on every screen.
                    child: SaveWarningFrame(
                      onFreeUp: () {
                        final context = _navigator.currentContext;
                        if (context == null) return;
                        unawaited(showFreeUpSpace(context));
                      },
                      // No edits while a sync writes its changes.
                      child: EditHoldFrame(
                        child: IncomingDropOverlay(child: child!),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The reader is the home screen: it opens on the setlist being played at
/// its current piece, or else the most recently opened score, rather one
/// whose PDF is here. An empty
/// library asks for a first import. [pop] opens the reader with that toolbar
/// popover open.
Widget homeScreen({ReaderPop? pop}) {
  final library = Library.shared;
  final setlist = library.activeSetlist;
  final entry = setlist?.resumeEntry;
  final recent = library.resumeScore;
  bool here(Score? s) => s != null && !Library.isMissing(s);
  if (entry != null && (here(entry.score) || !here(recent))) {
    return ReaderScreen(
      score: entry.score,
      setlist: setlist,
      setlistSlot: entry.slot,
      pop: pop,
    );
  }
  if (recent != null) return ReaderScreen(score: recent, pop: pop);
  return const EmptyLibraryScreen();
}
