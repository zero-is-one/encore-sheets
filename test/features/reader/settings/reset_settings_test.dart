import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/face/face_settings.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/annotation/layers/layers_window_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/link_look.dart';
import 'package:encore_sheets/features/reader/practice/instrument_key.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/reader/settings/reset_settings.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:encore_sheets/features/setlists/compact_setlists.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Reset puts every setting back, and keeps what the user made', () {
    resetSettings();
    final first = PrefsStore.toJson();

    GeneralSettings.shared.update(() => GeneralSettings.shared.stage = 2);
    ReaderPrefs.shared.autoHide = !ReaderPrefs.shared.autoHide;
    StylusPrefs.shared.update(
      () => StylusPrefs.shared
        ..leftHanded = true
        ..button = null
        ..pencil.clear(),
    );
    FaceSettings.shared.update(() => FaceSettings.shared.on = true);
    final tools = ToolSettings.shared;
    tools
      ..set(() {
        tools
          ..textSize = 40
          ..eraserSize = EraserSize.large
          ..stampsOpenPicker = false;
      })
      ..keepColor(const Color(0xFF123456));
    StampPrefs.shared
      ..setSize(60)
      ..toggleFavourite('forte');
    RailPrefs.shared
      ..moveTo(const Offset(1, 0.5))
      ..toggleExtra(RailExtra.ruler);
    LayersWindowPrefs.shared
      ..show(on: true)
      ..fold(on: true)
      ..moveTo(const Offset(0.5, 0.5));
    LinkLook.shared.update(() => LinkLook.shared.size = 40);
    instrumentKey.value = 3;
    compactSetlists.value = true;
    togglePin(ReaderTool.print);
    appLanguage.value = 'de';
    Profiles.shared.update(
      () => Profiles.shared.active = Profiles.shared.items.first,
    );
    MidiHub.shared.bind(
      ReaderAction.next,
      const MidiMessage(MidiKind.programChange),
    );
    DisplayModes.byUid(DisplayModes.portraitUid)!.options.twoUp = true;
    DisplayModes.live.paper = Paper.values.last;
    final own = DisplayModes.add('Stage', DisplayModes.all.first)
      ..options.fit = FitMode.width;
    DisplayModes.pin(own);
    Restrictions.shared.passcode = '1234';
    addTearDown(() => Restrictions.shared.passcode = null);

    resetSettings();
    final after = PrefsStore.toJson();
    const made = {'annotationTools', 'stamps', 'displayModes', 'restrictions'};
    for (final k in first.keys) {
      if (!made.contains(k)) expect(after[k], first[k], reason: k);
    }
    expect(LayersWindowPrefs.shared.open, isFalse);
    expect(LayersWindowPrefs.shared.folded, isFalse);
    expect(LayersWindowPrefs.shared.place, isNull);
    expect(MidiHub.shared.bindings[ReaderAction.next], isEmpty);
    expect(tools.textSize, 18);
    expect(tools.eraserSize, EraserSize.medium);
    expect(tools.stampsOpenPicker, isTrue);
    expect(tools.myColors, [const Color(0xFF123456)]);
    expect(StampPrefs.shared.size, StampPrefs.defaultSize);
    expect(StampPrefs.shared.favourites, contains('forte'));
    expect(DisplayModes.pinned, isNull);
    expect(DisplayModes.all.first, own);
    expect(own.options.fit, FitMode.width);
    expect(DisplayModes.byUid(DisplayModes.portraitUid)!.options.twoUp, false);
    expect(DisplayModes.all, hasLength(4));
    expect(Restrictions.shared.passcode, '1234');
  });
}
