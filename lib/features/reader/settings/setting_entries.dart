import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/choice_menu.dart';
import '../annotation/rail/tool_settings.dart';
import '../display_modes.dart';
import '../reader_models.dart';
import '../tabs/reader_tabs.dart';
import 'app_icon/app_icon_choice.dart';
import 'app_prefs.dart';
import 'general_settings.dart';
import 'pages/language_page.dart';
import 'prefs_store.dart';

/// The Settings card's categories, in sidebar order.
enum SettingsCategory {
  general(TablerIcons.adjustments),
  pageTurning(TablerIcons.arrows_left_right),
  display(TablerIcons.palette),
  annotation(TablerIcons.brush),
  presets(TablerIcons.stack_2),
  accessibility(TablerIcons.accessible),
  restrictions(TablerIcons.shield_lock),
  storage(TablerIcons.database),
  support(TablerIcons.help_circle);

  const SettingsCategory(this.icon);
  final IconData icon;

  String title(AppLocalizations l10n) => switch (this) {
    general => l10n.settingsSectionGeneral,
    pageTurning => l10n.settingsSectionPageTurning,
    display => l10n.settingsSectionDisplay,
    annotation => l10n.settingsSectionAnnotation,
    presets => l10n.settingsSectionPresets,
    accessibility => l10n.settingsAccessibility,
    restrictions => l10n.settingsRestrictions,
    storage => l10n.settingsSectionStorage,
    support => l10n.supportTitle,
  };
}

/// How a setting's row works.
enum SettingKind {
  /// A switch: flips in place.
  toggle,

  /// Opens a menu of its values.
  choice,

  /// Opens a page of its own.
  page,

  /// A whole category (Accessibility, Restrictions, Storage, Support).
  category,
}

/// The settings that search finds, and that the Settings card shows as
/// rows: each one's icon, name and category, and how to read and change
/// it. Presets aren't here: they're the user's own.
enum SettingEntry {
  autoLock(TablerIcons.lock, SettingsCategory.general, SettingKind.toggle),
  language(TablerIcons.language, SettingsCategory.general, SettingKind.page),
  search(TablerIcons.search, SettingsCategory.general, SettingKind.page),
  devices(TablerIcons.devices, SettingsCategory.general, SettingKind.page),
  appIcon(TablerIcons.square, SettingsCategory.general, SettingKind.page),
  gestures(
    TablerIcons.hand_finger,
    SettingsCategory.pageTurning,
    SettingKind.page,
  ),
  pageTurners(
    TablerIcons.command,
    SettingsCategory.pageTurning,
    SettingKind.page,
  ),
  midi(
    TablerIcons.plug_connected,
    SettingsCategory.pageTurning,
    SettingKind.page,
  ),
  transitions(
    TablerIcons.files,
    SettingsCategory.pageTurning,
    SettingKind.choice,
  ),
  flipScores(
    TablerIcons.list_details,
    SettingsCategory.pageTurning,
    SettingKind.choice,
  ),
  displayModes(
    TablerIcons.device_ipad_horizontal,
    SettingsCategory.display,
    SettingKind.page,
  ),
  paper(TablerIcons.file, SettingsCategory.display, SettingKind.choice),
  statusBar(
    TablerIcons.app_window,
    SettingsCategory.display,
    SettingKind.toggle,
  ),
  alwaysShowSeek(
    TablerIcons.dots,
    SettingsCategory.display,
    SettingKind.toggle,
  ),
  seekMagnifier(
    TablerIcons.zoom_in,
    SettingsCategory.display,
    SettingKind.toggle,
  ),
  alwaysShowTabs(
    TablerIcons.layout_navbar,
    SettingsCategory.display,
    SettingKind.toggle,
  ),
  autoHide(TablerIcons.eye_off, SettingsCategory.display, SettingKind.toggle),
  zoomOut(TablerIcons.zoom_out, SettingsCategory.display, SettingKind.toggle),
  pageAlign(
    TablerIcons.layout_align_top,
    SettingsCategory.display,
    SettingKind.choice,
  ),
  theme(TablerIcons.palette, SettingsCategory.display, SettingKind.page),
  stylus(TablerIcons.ballpen, SettingsCategory.annotation, SettingKind.page),
  variableWidth(
    TablerIcons.signature,
    SettingsCategory.annotation,
    SettingKind.choice,
  ),
  selectAfterCreate(
    TablerIcons.pointer,
    SettingsCategory.annotation,
    SettingKind.toggle,
  ),
  stampsOpenPicker(
    TablerIcons.rubber_stamp,
    SettingsCategory.annotation,
    SettingKind.toggle,
  ),
  shapesOpenPicker(
    TablerIcons.square,
    SettingsCategory.annotation,
    SettingKind.toggle,
  ),
  accessibility(
    TablerIcons.accessible,
    SettingsCategory.accessibility,
    SettingKind.category,
  ),
  restrictions(
    TablerIcons.shield_lock,
    SettingsCategory.restrictions,
    SettingKind.category,
  ),
  storage(TablerIcons.database, SettingsCategory.storage, SettingKind.category),
  support(
    TablerIcons.help_circle,
    SettingsCategory.support,
    SettingKind.category,
  );

  const SettingEntry(this.icon, this.category, this.kind);
  final IconData icon;
  final SettingsCategory category;
  final SettingKind kind;

  String label(AppLocalizations l10n) => switch (this) {
    autoLock => l10n.settingsAutoLock,
    language => l10n.settingsLanguage,
    search => l10n.settingsSearch,
    devices => l10n.settingsDevices,
    midi => 'MIDI',
    appIcon => l10n.settingsAppIcon,
    gestures => l10n.settingsGestures,
    pageTurners => l10n.settingsPageTurners,
    transitions => l10n.settingsPageTransitions,
    flipScores => l10n.settingsFlipScores,
    displayModes => l10n.settingsDisplayModes,
    paper => l10n.settingsPaper,
    statusBar => l10n.settingsShowStatusBar,
    alwaysShowSeek => l10n.settingsAlwaysShowSeek,
    seekMagnifier => l10n.settingsSeekMagnifier,
    alwaysShowTabs => l10n.settingsAlwaysShowTabs,
    autoHide => l10n.settingsAutoHideControls,
    zoomOut => l10n.settingsZoomOut,
    pageAlign => l10n.settingsPageAlign,
    theme => l10n.settingsTheme,
    stylus => l10n.settingsStylus,
    variableWidth => l10n.settingsVariableWidth,
    selectAfterCreate => l10n.settingsSelectAfterCreate,
    stampsOpenPicker => l10n.settingsStampsOpenPicker,
    shapesOpenPicker => l10n.settingsShapesOpenPicker,
    accessibility => l10n.settingsAccessibility,
    restrictions => l10n.settingsRestrictions,
    storage => l10n.settingsSectionStorage,
    support => l10n.supportTitle,
  };

  static GeneralSettings get _g => GeneralSettings.shared;
  static ReaderPrefs get _p => ReaderPrefs.shared;
  static ToolSettings get _t => ToolSettings.shared;

  /// A switch's state; null for every other kind.
  bool? get on => switch (this) {
    autoLock => _g.autoLock,
    statusBar => _g.statusBar,
    zoomOut => _g.zoomOut,
    alwaysShowSeek => _p.alwaysShowSeek,
    seekMagnifier => _p.seekMagnifier,
    alwaysShowTabs => _p.alwaysShowTabs,
    autoHide => _p.autoHide,
    selectAfterCreate => _t.selectAfterCreate,
    stampsOpenPicker => _t.stampsOpenPicker,
    shapesOpenPicker => _t.shapesOpenPicker,
    _ => null,
  };

  /// The value shown at the end of its row: a choice's current value, or
  /// what a page holds (the language, the theme); null when none.
  String? value(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      paper => DisplayModes.live.paper.label(l10n),
      displayModes => '${DisplayModes.shown.length}',
      transitions => _g.transition.label(l10n),
      flipScores => _g.flip.label(l10n),
      pageAlign => _g.pageAlign.label(l10n),
      variableWidth => _g.variableWidth.label(l10n),
      language => languageLabel(context, appLanguage.value),
      theme => stageName(l10n, _g.stage),
      appIcon =>
        AppIconSwitcher.instance.supported ? _g.appIcon.label(l10n) : null,
      _ => null,
    };
  }

  /// Flips a switch and saves; every other kind has nothing to flip.
  void flip() {
    switch (this) {
      case autoLock:
        _g.update(() => _g.autoLock = !_g.autoLock);
      case statusBar:
        _g.update(() => _g.statusBar = !_g.statusBar);
      case zoomOut:
        _g.update(() => _g.zoomOut = !_g.zoomOut);
      case alwaysShowSeek:
        _p.alwaysShowSeek = !_p.alwaysShowSeek;
      case seekMagnifier:
        _p.seekMagnifier = !_p.seekMagnifier;
      case alwaysShowTabs:
        _p.alwaysShowTabs = !_p.alwaysShowTabs;
        ReaderTabs.shared.prefsChanged();
      case autoHide:
        _p.autoHide = !_p.autoHide;
      case selectAfterCreate:
        _t.set(() => _t.selectAfterCreate = !_t.selectAfterCreate);
      case stampsOpenPicker:
        _t.set(() => _t.stampsOpenPicker = !_t.stampsOpenPicker);
      case shapesOpenPicker:
        _t.set(() => _t.shapesOpenPicker = !_t.shapesOpenPicker);
      default:
        return;
    }
    PrefsStore.save();
  }

  /// What a choice's menu offers, the current value checked; empty for
  /// every other kind. Picking one saves it, then runs [then].
  List<MenuChoice> choices(AppLocalizations l10n, {VoidCallback? then}) {
    List<MenuChoice> of<T>(
      List<T> values,
      T current,
      String Function(T) label,
      ValueChanged<T> set, {
      String? Function(T)? hint,
    }) => MenuChoice.of(
      values,
      current: current,
      label: label,
      hint: hint,
      onPick: (v) {
        set(v);
        PrefsStore.save();
        then?.call();
      },
    );
    return switch (this) {
      paper => of(
        Paper.values,
        DisplayModes.live.paper,
        (v) => v.label(l10n),
        hint: (v) => v.hint(l10n),
        (v) {
          DisplayModes.live.paper = v;
          DisplayModes.changed.value++;
          DisplayModes.relay?.call();
        },
      ),
      transitions => of(
        PageTransition.values,
        _g.transition,
        (v) => v.label(l10n),
        hint: (v) => v.hint(l10n),
        (v) => _g.update(() => _g.transition = v),
      ),
      flipScores => of(
        FlipScores.values,
        _g.flip,
        (v) => v.label(l10n),
        hint: (v) => v.hint(l10n),
        (v) => _g.update(() => _g.flip = v),
      ),
      pageAlign => of(
        PageAlign.values,
        _g.pageAlign,
        (v) => v.label(l10n),
        (v) => _g.update(() => _g.pageAlign = v),
      ),
      variableWidth => of(
        VariableWidth.values,
        _g.variableWidth,
        (v) => v.label(l10n),
        hint: (v) => v.hint(l10n),
        (v) => _g.update(() => _g.variableWidth = v),
      ),
      _ => const [],
    };
  }
}
