import '../../face/face_settings.dart';
import '../../midi/midi_hub.dart';
import '../../setlists/compact_setlists.dart';
import '../annotation/layers/layers_window_prefs.dart';
import '../annotation/rail/rail_prefs.dart';
import '../annotation/rail/tool_settings.dart';
import '../annotation/stamps/stamps.dart';
import '../display_modes.dart';
import '../marks/link_look.dart';
import '../practice/instrument_key.dart';
import '../practice/notes/notes_tab.dart';
import '../reader_models.dart';
import '../tabs/reader_tabs.dart';
import '../widgets/reader_tools.dart';
import 'app_prefs.dart';
import 'double_press.dart';
import 'general_settings.dart';
import 'prefs_store.dart';

/// Settings › General › Reset: puts every setting back as it was on first
/// run, and saves.
///
/// What the user made stays: saved pens, layers, stamps (and the starred
/// ones), text styles, My colors, presets and their own display modes. So do
/// the passcode and what it locks, paired MIDI devices, cloud accounts and
/// backups, and what's kept with each score. So does the app icon, which is
/// the launcher's.
void resetSettings() {
  GeneralSettings.shared.reset();
  readerFromJson(ReaderPrefs.shared, readerToJson(ReaderPrefs()));
  ReaderTabs.shared.prefsChanged();
  InputBindings.shared.restoreDefaults();
  DoublePress.shared.milliseconds = 0;
  // Leaves them while Restrictions lock MIDI.
  MidiHub.shared.restoreBindings({
    for (final a in ReaderAction.values) a: const [],
  });
  FaceSettings.shared.fromJson(const {});
  StylusPrefs.shared.update(
    () => stylusFromJson(StylusPrefs.shared, stylusToJson(StylusPrefs())),
  );
  _resetAnnotation();
  _resetDisplay();
  instrumentKey.value = 0;
  compactSetlists.value = false;
  setlistNotesTab.value = false;
  pinnedToolsFromJson(null);
  appLanguage.value = 'Device';
  Profiles.shared.update(() => Profiles.shared.active = null);
  PrefsStore.save();
}

/// The annotation tools' settings, the toolbar and the look of links.
void _resetAnnotation() {
  final tools = ToolSettings.shared;
  final made = tools.toJson();
  tools.fromJson({
    for (final kept in const [
      'pen',
      'textFavourites',
      'myColors',
      'selectHintSeen',
    ])
      kept: made[kept],
  });
  StampPrefs.shared
    ..setSize(StampPrefs.defaultSize)
    ..setOpacity(1)
    ..setColor(StampPrefs.defaultColor);
  RailPrefs.shared.fromJson({
    'x': RailPrefs.defaultAt.dx,
    'y': RailPrefs.defaultAt.dy,
    'flat': true,
    'extras': const <Object?>[],
  });
  LayersWindowPrefs.shared.fromJson(const {});
  LinkLook.shared.update(() => LinkLook.shared.fromJson(const {}));
}

/// Paper, auto-advance's timing and the built-in display modes. The user's
/// own modes stay, first as when they were added.
void _resetDisplay() {
  // An edit just made to one of them is kept.
  DisplayModes.settle();
  final own = [
    for (final m in DisplayModes.all)
      if (!m.builtIn) m,
  ];
  DisplayModes.reset();
  DisplayModes.all.insertAll(0, own);
  DisplayModes.changed.value++;
  DisplayModes.relay?.call();
}
