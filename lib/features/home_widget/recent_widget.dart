import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../reader/search/recent_searches.dart';
import '../reader/settings/app_prefs.dart' show appLanguage;
import 'recent_summary.dart';

/// Keeps the home screen widget (Recently played) up to date: hands the
/// native side a new [recentSummary] ("encore/recent_widget": `show`)
/// whenever it changes, with the library, the setlists opened or the
/// language, and as the app leaves the screen. The native side keeps it for
/// while the app is closed, and redraws the widget.
class RecentWidget with WidgetsBindingObserver {
  RecentWidget();

  static final shared = RecentWidget();

  static const channel = MethodChannel('encore/recent_widget');

  Library? _library;
  String? _sent;
  bool _queued = false;

  void start() {
    if (_library != null) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    Library.replaced.addListener(_follow);
    appLanguage.addListener(_changed);
    RecentSearches.shared.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    _follow();
  }

  @visibleForTesting
  void stop() {
    Library.replaced.removeListener(_follow);
    appLanguage.removeListener(_changed);
    RecentSearches.shared.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    _library?.removeListener(_changed);
    _library = null;
  }

  /// Listens to the library in use: a restore replaces it.
  void _follow() {
    _library?.removeListener(_changed);
    _library = Library.shared..addListener(_changed);
    _changed();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => _changed();

  /// Opening a score and turning its pages tell no one: caught up with as
  /// the home screen comes into view.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _changed();
  }

  /// Several changes at once are sent as one.
  void _changed() {
    if (_queued) return;
    _queued = true;
    scheduleMicrotask(() {
      _queued = false;
      if (_library != null) unawaited(_send());
    });
  }

  Future<void> _send() async {
    final locale =
        localeForLanguage(appLanguage.value) ??
        resolveAppLocale(
          WidgetsBinding.instance.platformDispatcher.locales,
          AppLocalizations.supportedLocales,
        );
    final summary = jsonEncode(
      recentSummary(
        Library.shared,
        lookupAppLocalizations(locale),
        setlistIds: RecentSearches.shared.setlistIds,
      ),
    );
    if (summary == _sent) return;
    _sent = summary;
    try {
      await channel.invokeMethod<void>('show', summary);
    } on MissingPluginException {
      // A build without the native side.
    } on PlatformException catch (e) {
      debugPrint('Could not update the home screen widget: $e');
      _sent = null;
    }
  }
}
