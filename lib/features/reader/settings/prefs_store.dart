import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/storage/app_storage.dart';
import '../annotation/annotation_session.dart';
import '../annotation/drawing_presets.dart';
import '../annotation/rail/rail_prefs.dart';
import '../annotation/rail/tool_settings.dart';
import '../annotation/stamps/stamps.dart';
import '../marks/link_look.dart';
import '../reader_models.dart';
import '../score_display.dart';
import '../widgets/reader_tools.dart';
import 'app_prefs.dart';
import 'general_settings.dart';
import 'prefs_json.dart';

export 'prefs_json.dart';

/// Saving and loading every preference (`prefs.json`): reader gestures,
/// key bindings, face gestures, restrictions, stylus, language, setting
/// presets, general settings, pinned tools, drawing pens and
/// layers, the display options, and per-score reading memory (the page
/// each score was left on).
abstract final class PrefsStore {
  static bool _listening = false;

  /// Reads `prefs.json` into the shared settings objects, then saves them
  /// whenever any of them changes.
  static void load() {
    final j = AppStorage.read('prefs');
    if (j != null) _apply(j);
    if (_listening) return;
    _listening = true;
    for (final l in <Listenable>[
      GeneralSettings.shared,
      InputBindings.shared,
      FaceTurns.shared,
      Restrictions.shared,
      StylusPrefs.shared,
      Profiles.shared,
      StampPrefs.shared,
      ToolSettings.shared,
      LinkLook.shared,
      pinnedTools,
      appLanguage,
    ]) {
      l.addListener(save);
    }
    AppStorage.beforeFlush.add(save);
  }

  /// Writes every preference (soon; see [AppStorage.write]).
  static void save() => AppStorage.write('prefs', toJson());

  static Map<String, Object?> toJson() => {
    'reader': readerToJson(ReaderPrefs.shared),
    'general': GeneralSettings.shared.toJson(),
    'stylus': stylusToJson(StylusPrefs.shared),
    'keys': {
      for (final e in InputBindings.shared.keys.entries)
        e.key.name: [for (final k in e.value) k.keyId],
    },
    'face': {
      'on': FaceTurns.shared.on,
      'mode': FaceTurns.shared.mode.name,
      'threshold': FaceTurns.shared.threshold,
      'reverse': FaceTurns.shared.reverse,
    },
    'restrictions': {
      'passcode': Restrictions.shared.passcode,
      'locked': [for (final r in Restrictions.shared.locked) r.name],
    },
    'language': appLanguage.value,
    'profiles': [
      for (final p in Profiles.shared.items)
        {'name': p.name, 'summary': p.summary, 'settings': p.settings},
    ],
    'activeProfile': Profiles.shared.active?.name,
    'pens': [
      for (final p in AnnotationSession.presets)
        {
          'name': p.name,
          'color': p.color.toARGB32(),
          'width': p.width,
          'opacity': p.opacity,
        },
    ],
    'layers': [
      for (final l in AnnotationSession.layers)
        {'id': l.id, 'name': l.name, 'visible': l.visible},
    ],
    'activeLayer': AnnotationSession.activeLayer,
    'stamps': StampPrefs.shared.toJson(),
    'annotationRail': RailPrefs.shared.toJson(),
    'annotationTools': ToolSettings.shared.toJson(),
    'linkLook': LinkLook.shared.toJson(),
    'pinnedTools': pinnedToolsToJson(),
    'guideSeen': ReaderOnboarding.gestureGuideSeen,
    'lastPage': {
      for (final e in ReaderMemory.lastPage.entries) '${e.key}': e.value,
    },
    'displayDefault': displayToJson(DisplayOptions.everywhere),
    'displayByLibrary': {
      for (final e in DisplayOptions.byLibrary.entries)
        e.key: displayToJson(e.value),
    },
    'displayByScore': ScoreDisplays.toJson(),
  };

  static void _apply(Map<String, Object?> j) {
    Map<String, Object?> map(Object? o) => ((o as Map?) ?? const {}).cast();
    readerFromJson(ReaderPrefs.shared, map(j['reader']));
    GeneralSettings.shared.fromJson(map(j['general']));
    stylusFromJson(StylusPrefs.shared, map(j['stylus']));
    final keys = map(j['keys']);
    for (final a in ReaderAction.values) {
      if (keys[a.name] case final List<Object?> ids) {
        InputBindings.shared.keys[a] = [
          for (final id in ids) ?LogicalKeyboardKey.findKeyByKeyId(id! as int),
        ];
      }
    }
    final face = map(j['face']);
    FaceTurns.shared
      ..on = face['on'] as bool? ?? false
      ..mode = FaceMode.values.asNameMap()[face['mode']] ?? FaceMode.head
      ..threshold = (face['threshold'] as num?)?.toDouble() ?? 0.5
      ..reverse = face['reverse'] as bool? ?? false;
    final r = map(j['restrictions']);
    Restrictions.shared
      ..passcode = r['passcode'] as String?
      ..locked.clear()
      ..locked.addAll([
        for (final n in (r['locked'] as List?) ?? const [])
          ?Restriction.values.asNameMap()[n],
      ]);
    appLanguage.value = j['language'] as String? ?? 'Device';
    if (j['profiles'] case final List<Object?> list) {
      Profiles.shared.items
        ..clear()
        ..addAll([
          for (final p in list.cast<Map<Object?, Object?>>())
            SettingsProfile(
              p['name']! as String,
              p['summary'] as String? ?? '',
              settings: map(p['settings']),
            ),
        ]);
      final active = j['activeProfile'];
      Profiles.shared.active = Profiles.shared.items
          .where((p) => p.name == active)
          .firstOrNull;
    }
    if (j['pens'] case final List<Object?> pens) {
      AnnotationSession.presets
        ..clear()
        ..addAll([
          for (final p in pens.cast<Map<Object?, Object?>>())
            NamedPreset(
              p['name']! as String,
              Color(p['color']! as int),
              (p['width']! as num).toDouble(),
              (p['opacity']! as num).toDouble(),
            ),
        ]);
    }
    if (j['layers'] case final List<Object?> layers) {
      AnnotationSession.layers
        ..clear()
        ..addAll([
          for (final l in layers.cast<Map<Object?, Object?>>())
            AnnotationLayer(
              l['name']! as String,
              visible: l['visible'] as bool? ?? true,
              id: l['id'] as int?,
            ),
        ]);
    }
    AnnotationSession.activeLayer = (j['activeLayer'] as int? ?? 0).clamp(
      0,
      AnnotationSession.layers.length - 1,
    );
    StampPrefs.shared.fromJson(map(j['stamps']));
    RailPrefs.shared.fromJson(map(j['annotationRail']));
    ToolSettings.shared.fromJson(map(j['annotationTools']));
    LinkLook.shared.fromJson(map(j['linkLook']));
    pinnedToolsFromJson(j['pinnedTools']);
    ReaderOnboarding.gestureGuideSeen = j['guideSeen'] as bool? ?? false;
    for (final e in map(j['lastPage']).entries) {
      ReaderMemory.lastPage[int.parse(e.key)] = e.value! as int;
    }
    // Display options used to be kept whole per score ('display'); those
    // are left behind. Overrides now live in 'displayByScore'.
    if (j['displayDefault'] case final Map<Object?, Object?> d) {
      DisplayOptions.everywhere = displayFromJson(d.cast());
    }
    // Each library's own display options.
    for (final e in map(j['displayByLibrary']).entries) {
      DisplayOptions.byLibrary[e.key] = displayFromJson(map(e.value));
    }
    // Scores that override some of the display options.
    ScoreDisplays.fromJson(map(j['displayByScore']));
    // Page advance › Half page moved to the Display card's Turn by.
    if (map(j['general'])['advance'] == 'half') {
      DisplayOptions.everywhere.halfTurns = true;
    }
  }
}

/// Applying and capturing setting presets.
extension ProfileActions on Profiles {
  /// The current reader, display, page-turning and stylus settings.
  static Map<String, Object?> capture() => {
    'reader': readerToJson(ReaderPrefs.shared),
    'general': GeneralSettings.shared.toJson(),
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
      () => GeneralSettings.shared.fromJson(map('general')),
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

/// Puts reader gestures and key bindings back to their first-run values.
void resetReaderPrefs() {
  readerFromJson(ReaderPrefs.shared, readerToJson(ReaderPrefs()));
  InputBindings.shared.restoreDefaults();
}
