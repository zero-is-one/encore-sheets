import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/values/recent_values.dart';
import '../../face/face_settings.dart';
import '../../setlists/compact_setlists.dart';
import '../annotation/annotation_session.dart';
import '../annotation/drawing_presets.dart';
import '../annotation/layers/layers_window_prefs.dart';
import '../annotation/layers/shared_layers.dart';
import '../annotation/rail/rail_prefs.dart';
import '../annotation/rail/tool_settings.dart';
import '../annotation/stamps/stamps.dart';
import '../display_modes.dart';
import '../marks/link_look.dart';
import '../practice/instrument_key.dart';
import '../practice/notes/notes_tab.dart';
import '../reader_models.dart';
import '../widgets/reader_tools.dart';
import 'app_prefs.dart';
import 'double_press.dart';
import 'general_settings.dart';
import 'prefs_json.dart';

export 'prefs_json.dart';

/// Saving and loading every preference (`prefs.json`): reader gestures,
/// key bindings, ignored double presses, face gestures, restrictions, stylus, language, the
/// player's instrument key, the setlist editor's compact view, setting presets, general settings, pinned tools, recent list values, drawing
/// pens, shared layers, the display options, and per-score reading memory (the page
/// each score was left on).
abstract final class PrefsStore {
  static bool _listening = false;

  /// Reads `prefs.json` into the shared settings objects, then saves them
  /// whenever any of them changes.
  static void load() {
    final j = AppStorage.read('prefs');
    // Not added to the pages known: those are the replaced library's, after
    // a restore. (Scores shared for a session, below 0, are in neither.)
    final pages = (j?['lastPage'] as Map?) ?? const {};
    ReaderMemory.lastPage = {
      for (final e in ReaderMemory.lastPage.entries)
        if (e.key < 0) e.key: e.value,
      for (final e in pages.entries)
        int.parse(e.key as String): e.value! as int,
    };
    if (j != null) _apply(j);
    if (_listening) return;
    _listening = true;
    for (final l in <Listenable>[
      GeneralSettings.shared,
      InputBindings.shared,
      DoublePress.shared,
      FaceSettings.shared,
      Restrictions.shared,
      StylusPrefs.shared,
      Profiles.shared,
      StampPrefs.shared,
      RecentValues.shared,
      ToolSettings.shared,
      LinkLook.shared,
      pinnedTools,
      appLanguage,
      instrumentKey,
      compactSetlists,
      setlistNotesTab,
    ]) {
      l.addListener(save);
    }
    AppStorage.beforeFlush.add(save);
  }

  /// Only the language and the look, for the recovery screen: nothing is
  /// saved back, and [load] still reads the rest once the library opens.
  static void loadLook() {
    final j = AppStorage.read('prefs');
    if (j == null) return;
    appLanguage.value = j['language'] as String? ?? 'Device';
    GeneralSettings.shared.fromJson(
      ((j['general'] as Map?) ?? const {}).cast(),
    );
  }

  /// Writes every preference (soon; see [AppStorage.write]), unless they're
  /// saved as they are: each flush asks, and a write counts as a change to
  /// back up.
  static void save() {
    final now = jsonEncode(toJson());
    if (now == jsonEncode(AppStorage.read('prefs'))) return;
    // Its own copy, which later changes don't reach.
    AppStorage.write('prefs', (jsonDecode(now) as Map).cast());
  }

  static Map<String, Object?> toJson() => {
    'reader': readerToJson(ReaderPrefs.shared),
    'general': GeneralSettings.shared.toJson(),
    'stylus': stylusToJson(StylusPrefs.shared),
    'keys': {
      for (final e in InputBindings.shared.keys.entries)
        e.key.name: [for (final k in e.value) k.keyId],
    },
    'ignoreDoublePresses': DoublePress.shared.milliseconds,
    'face': FaceSettings.shared.toJson(),
    'restrictions': {
      'passcode': Restrictions.shared.passcode,
      'locked': [for (final r in Restrictions.shared.locked) r.name],
      'wrongTries': Restrictions.shared.wrongTries,
      'waitUntil': ?Restrictions.shared.waitUntil?.millisecondsSinceEpoch,
    },
    'language': appLanguage.value,
    'instrumentKey': instrumentKey.value,
    'compactSetlists': compactSetlists.value,
    'setlistNotesTab': setlistNotesTab.value,
    'profiles': [
      for (final p in Profiles.shared.items)
        {
          'name': p.name,
          'summary': p.summary,
          // Null for the user's own: a preset saved without this is from
          // before built-in ones had ids ([profileFromJson]).
          'builtIn': p.builtIn?.name,
          'settings': p.settings,
        },
    ],
    'activeProfile': Profiles.shared.active?.key,
    'pens': [for (final p in AnnotationSession.presets) p.toJson()],
    ...SharedLayers.toJson(),
    'stamps': StampPrefs.shared.toJson(),
    'recentValues': RecentValues.shared.toJson(),
    'annotationRail': RailPrefs.shared.toJson(),
    'layersWindow': LayersWindowPrefs.shared.toJson(),
    'annotationTools': ToolSettings.shared.toJson(),
    'linkLook': LinkLook.shared.toJson(),
    'pinnedTools': pinnedToolsToJson(),
    'guideSeen': ReaderOnboarding.gestureGuideSeen,
    'lastPage': {
      // (Scores shared for a session are below 0.)
      for (final e in ReaderMemory.lastPage.entries)
        if (e.key >= 0) '${e.key}': e.value,
    },
    // Paper and auto-advance's timing, for every display mode.
    'displayDefault': displayToJson(DisplayModes.live),
    'displayModes': DisplayModes.toJson(),
  };

  static void _apply(Map<String, Object?> j) {
    Map<String, Object?> map(Object? o) => ((o as Map?) ?? const {}).cast();
    readerFromJson(ReaderPrefs.shared, map(j['reader']));
    GeneralSettings.shared.fromJson(map(j['general']));
    stylusFromJson(StylusPrefs.shared, map(j['stylus']));
    InputBindings.shared.applySaved(map(j['keys']));
    DoublePress.shared.milliseconds = j['ignoreDoublePresses'] as int? ?? 0;
    FaceSettings.shared.fromJson(map(j['face']));
    final r = map(j['restrictions']);
    Restrictions.shared
      ..passcode = r['passcode'] as String?
      ..locked.clear()
      ..locked.addAll([
        for (final n in (r['locked'] as List?) ?? const [])
          ?Restriction.values.asNameMap()[n],
      ])
      ..wrongTries = r['wrongTries'] as int? ?? 0
      ..waitUntil = switch (r['waitUntil']) {
        final int at => DateTime.fromMillisecondsSinceEpoch(at),
        _ => null,
      };
    appLanguage.value = j['language'] as String? ?? 'Device';
    instrumentKey.restore(j['instrumentKey']);
    compactSetlists.value = j['compactSetlists'] as bool? ?? false;
    setlistNotesTab.value = j['setlistNotesTab'] as bool? ?? false;
    if (j['profiles'] case final List<Object?> list) {
      final saved = list.cast<Map<Object?, Object?>>();
      // One with an id: saved since built-in ones have them.
      final ids = saved.any((p) => p.containsKey('builtIn'));
      final items = Profiles.shared.items
        ..clear()
        ..addAll([
          for (final p in saved)
            profileFromJson(p, map(p['settings']), byName: !ids),
        ]);
      final active = j['activeProfile'];
      Profiles.shared.active =
          items.where((p) => p.key == active).firstOrNull ??
          items
              .where((p) => p.name.isEmpty && p.builtIn?.legacyName == active)
              .firstOrNull;
    }
    if (j['pens'] case final List<Object?> pens when pens.isNotEmpty) {
      AnnotationSession.presets
        ..clear()
        ..addAll([
          for (final p in pens.cast<Map<Object?, Object?>>())
            NamedPreset.fromJson(p),
        ]);
    }
    SharedLayers.fromJson(j);
    StampPrefs.shared.fromJson(map(j['stamps']));
    RecentValues.shared.fromJson(map(j['recentValues']));
    RailPrefs.shared.fromJson(map(j['annotationRail']));
    LayersWindowPrefs.shared.fromJson(map(j['layersWindow']));
    ToolSettings.shared.fromJson(map(j['annotationTools']));
    LinkLook.shared.fromJson(map(j['linkLook']));
    pinnedToolsFromJson(j['pinnedTools']);
    ReaderOnboarding.gestureGuideSeen = j['guideSeen'] as bool? ?? false;
    // Display options per library ('displayByLibrary') and per score
    // ('displayByScore') are left behind: display modes replaced them.
    if (j['displayDefault'] case final Map<Object?, Object?> d) {
      DisplayModes.live = displayFromJson(d.cast());
    }
    DisplayModes.fromJson(map(j['displayModes']));
    // Stylus › Pressure changes width went; Variable width › Off does it.
    if (map(j['stylus'])['pressure'] == false) {
      GeneralSettings.shared.variableWidth = VariableWidth.off;
    }
  }

  /// A saved preset. Built-in ones saved before their names were
  /// translated carry their English name and summary: those read as "not
  /// renamed" and "not updated", so they follow the language. Not without
  /// [byName] (others saved with it have ids): one with such a name and no
  /// id is then the user's own.
  static SettingsProfile profileFromJson(
    Map<Object?, Object?> p,
    Map<String, Object?> settings, {
    bool byName = true,
  }) {
    var name = p['name'] as String? ?? '';
    var summary = p['summary'] as String? ?? '';
    var builtIn = BuiltInProfile.values.asNameMap()[p['builtIn']];
    if (byName && !p.containsKey('builtIn')) {
      builtIn = BuiltInProfile.values
          .where((b) => b.legacyName == name)
          .firstOrNull;
    }
    if (builtIn != null) {
      if (name == builtIn.legacyName) name = '';
      if (summary == builtIn.legacySummary) summary = '';
    }
    return SettingsProfile(name, summary, settings: settings, builtIn: builtIn);
  }
}

/// Applying and capturing setting presets.
extension ProfileActions on Profiles {
  /// The current reader, display, page-turning and stylus settings. Not
  /// the app icon: changing that is the system's to do ([AppIconPage]).
  static Map<String, Object?> capture() => {
    'reader': readerToJson(ReaderPrefs.shared),
    'general': GeneralSettings.shared.toJson()..remove('appIcon'),
    'stylus': stylusToJson(StylusPrefs.shared),
  };

  /// Saves the current settings as a new preset named [name] and marks it
  /// active. Its summary is written in [l10n]'s language.
  SettingsProfile saveCurrent(String name, AppLocalizations l10n) {
    final made = SettingsProfile(name, _summary(l10n), settings: capture());
    update(() {
      items.add(made);
      active = made;
    });
    return made;
  }

  /// Replaces [p]'s settings with the current ones.
  void recapture(SettingsProfile p, AppLocalizations l10n) => update(() {
    p
      ..settings = capture()
      ..summary = _summary(l10n);
  });

  /// Changes the settings [p] holds, and marks it active.
  void apply(SettingsProfile p) {
    Map<String, Object?> map(String k) =>
        ((p.settings[k] as Map?) ?? const {}).cast();
    readerFromJson(ReaderPrefs.shared, map('reader'));
    StylusPrefs.shared.update(
      () => stylusFromJson(StylusPrefs.shared, map('stylus')),
    );
    GeneralSettings.shared.update(
      () => GeneralSettings.shared.fromJson({
        ...map('general'),
        // Presets saved before it was left out still have it.
        'appIcon': null,
      }),
    );
    update(() => active = p);
    PrefsStore.save();
  }

  static String _summary(AppLocalizations l10n) {
    final r = ReaderPrefs.shared;
    final g = GeneralSettings.shared;
    return [
      if (r.autoHide)
        l10n.settingsSummaryControlsHide
      else
        l10n.settingsSummaryControlsStay,
      if (r.tapZones)
        l10n.settingsSummaryTapZones
      else
        l10n.settingsSummaryNoTapZones,
      if (!r.swipe) l10n.settingsSummaryNoSwipes,
      if (g.autoLock)
        l10n.settingsSummaryScreenMaySleep
      else
        l10n.settingsSummaryScreenStaysOn,
      l10n.settingsSummaryTransitions(g.transition.label(l10n).toLowerCase()),
    ].join(' · ').replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase());
  }
}
