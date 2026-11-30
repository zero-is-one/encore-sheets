import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/storage/app_storage.dart';
import '../annotation/annotation_session.dart';
import '../annotation/drawing_presets.dart';
import '../reader_models.dart';
import 'app_prefs.dart';
import 'general_settings.dart';

/// Saving and loading every preference (`prefs.json`): reader gestures,
/// key bindings, face gestures, restrictions, stylus, language, setting
/// presets, the assistant server, general settings, drawing pens and
/// layers, and per-score reading memory (page left on, remembered display
/// options).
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
      AiConnections.shared,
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
    'ai': {
      'server': AiConnections.shared.server,
      'assistants': AiConnections.shared.assistants,
      'lastSync': AiConnections.shared.lastSync,
    },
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
    'guideSeen': ReaderOnboarding.gestureGuideSeen,
    'lastPage': {
      for (final e in ReaderMemory.lastPage.entries) '${e.key}': e.value,
    },
    'display': {
      for (final e in DisplayOptions.remembered.entries)
        '${e.key}': displayToJson(e.value),
    },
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
    final ai = map(j['ai']);
    AiConnections.shared
      ..server = ai['server'] as String? ?? AiConnections.shared.server
      ..lastSync = ai['lastSync'] as String? ?? 'Never';
    if (ai['assistants'] case final List<Object?> list) {
      AiConnections.shared.assistants
        ..clear()
        ..addAll(list.cast<String>());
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
    ReaderOnboarding.gestureGuideSeen = j['guideSeen'] as bool? ?? false;
    for (final e in map(j['lastPage']).entries) {
      ReaderMemory.lastPage[int.parse(e.key)] = e.value! as int;
    }
    for (final e in map(j['display']).entries) {
      DisplayOptions.remembered[int.parse(e.key)] = displayFromJson(
        map(e.value),
      );
    }
  }
}

Map<String, Object?> readerToJson(ReaderPrefs p) => {
  'alwaysShowSeek': p.alwaysShowSeek,
  'autoHide': p.autoHide,
  'pagePill': p.pagePill,
  'tapZones': p.tapZones,
  'swipe': p.swipe,
  'holdToAnnotate': p.holdToAnnotate,
  'left': p.left.name,
  'right': p.right.name,
  'leftEdge': p.leftEdge,
  'rightEdge': p.rightEdge,
  'corners': p.corners,
  'topLeft': p.topLeft.name,
  'topRight': p.topRight.name,
};

void readerFromJson(ReaderPrefs p, Map<String, Object?> j) {
  p
    ..alwaysShowSeek = j['alwaysShowSeek'] as bool? ?? p.alwaysShowSeek
    ..autoHide = j['autoHide'] as bool? ?? p.autoHide
    ..pagePill = j['pagePill'] as bool? ?? p.pagePill
    ..tapZones = j['tapZones'] as bool? ?? p.tapZones
    ..swipe = j['swipe'] as bool? ?? p.swipe
    ..holdToAnnotate = j['holdToAnnotate'] as bool? ?? p.holdToAnnotate
    ..left = ZoneAction.values.asNameMap()[j['left']] ?? p.left
    ..right = ZoneAction.values.asNameMap()[j['right']] ?? p.right
    ..leftEdge = (j['leftEdge'] as num?)?.toDouble() ?? p.leftEdge
    ..rightEdge = (j['rightEdge'] as num?)?.toDouble() ?? p.rightEdge
    ..corners = j['corners'] as bool? ?? p.corners
    ..topLeft = CornerAction.values.asNameMap()[j['topLeft']] ?? p.topLeft
    ..topRight = CornerAction.values.asNameMap()[j['topRight']] ?? p.topRight;
}

Map<String, Object?> stylusToJson(StylusPrefs s) => {
  'pressure': s.pressure,
  'tilt': s.tilt,
  'startOnTouch': s.startOnTouch,
  'returnOnLift': s.returnOnLift,
  'returnDelay': s.returnDelay,
  'button': s.button,
  'fingerDraws': s.fingerDraws,
};

void stylusFromJson(StylusPrefs s, Map<String, Object?> j) {
  s
    ..pressure = j['pressure'] as bool? ?? s.pressure
    ..tilt = j['tilt'] as bool? ?? s.tilt
    ..startOnTouch = j['startOnTouch'] as bool? ?? s.startOnTouch
    ..returnOnLift = j['returnOnLift'] as bool? ?? s.returnOnLift
    ..returnDelay = j['returnDelay'] as int? ?? s.returnDelay
    ..button = j['button'] as String? ?? s.button
    ..fingerDraws = j['fingerDraws'] as bool? ?? s.fingerDraws;
}

Map<String, Object?> displayToJson(DisplayOptions d) => {
  'twoUp': d.twoUp,
  'halfPage': d.halfPage,
  'paper': d.paper.name,
  'fit': d.fit.name,
  'continuous': d.continuous,
  'remember': d.remember,
  'reflow': d.reflow,
  'pageSeconds': d.pageSeconds,
  'scrollSeconds': d.scrollSeconds,
  'scrollNext': d.scrollNext,
};

DisplayOptions displayFromJson(Map<String, Object?> j) => DisplayOptions()
  ..twoUp = j['twoUp'] as bool? ?? false
  ..halfPage = j['halfPage'] as bool? ?? false
  ..paper = Paper.values.asNameMap()[j['paper']] ?? Paper.white
  ..fit = FitMode.values.asNameMap()[j['fit']] ?? FitMode.best
  ..continuous = j['continuous'] as bool? ?? false
  ..remember = j['remember'] as bool? ?? true
  ..reflow = j['reflow'] as bool? ?? false
  ..pageSeconds = j['pageSeconds'] as int? ?? 12
  ..scrollSeconds = j['scrollSeconds'] as int? ?? 18
  ..scrollNext = j['scrollNext'] as bool? ?? true;

/// Applying and capturing setting presets.
extension ProfileActions on Profiles {
  /// The current reader, display, page-turning and stylus settings.
  static Map<String, Object?> capture() => {
    'reader': readerToJson(ReaderPrefs.shared),
    'general': GeneralSettings.shared.toJson(),
    'stylus': stylusToJson(StylusPrefs.shared),
  };

  /// Saves the current settings as a new preset named [name] and marks it
  /// active.
  SettingsProfile saveCurrent(String name) {
    final made = SettingsProfile(name, _summary(), settings: capture());
    update(() {
      items.add(made);
      active = made;
    });
    return made;
  }

  /// Replaces [p]'s settings with the current ones.
  void recapture(SettingsProfile p) => update(() {
    p
      ..settings = capture()
      ..summary = _summary();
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

  static String _summary() {
    final r = ReaderPrefs.shared;
    final g = GeneralSettings.shared;
    return [
      if (r.autoHide) 'controls hide' else 'controls stay',
      if (r.tapZones) 'tap zones' else 'no tap zones',
      if (!r.swipe) 'no swipes',
      if (g.autoLock) 'screen may sleep' else 'screen stays on',
      'transitions ${g.transition.label.toLowerCase()}',
    ].join(' · ').replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase());
  }
}

/// Puts reader gestures and key bindings back to their first-run values.
void resetReaderPrefs() {
  readerFromJson(ReaderPrefs.shared, readerToJson(ReaderPrefs()));
  InputBindings.shared.restoreDefaults();
}
