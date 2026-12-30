import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../backup/widgets/inline_confirm.dart';
import '../../storage/widgets/storage_page.dart';
import '../display_modes.dart';
import '../search/recent_searches.dart';
import '../widgets/reader_dialogs.dart';
import 'app_prefs.dart';
import 'general_settings.dart';
import 'pages/app_icon_page.dart';
import 'pages/display_mode_page.dart';
import 'pages/display_modes_page.dart';
import 'pages/general_pages.dart';
import 'pages/gestures_page.dart';
import 'pages/language_page.dart';
import 'pages/midi_page.dart';
import 'pages/page_turners_page.dart';
import 'pages/profile_page.dart';
import 'pages/restrictions_page.dart';
import 'pages/stylus_page.dart';
import 'pages/support_page.dart';
import 'prefs_store.dart';
import 'reset_settings.dart';
import 'setting_entries.dart';
import 'settings_rows.dart';
import 'settings_split_view.dart';

part 'app_settings_sections.dart';

/// App settings (Settings in the Tools menu): a sidebar of categories
/// ([SettingsCategory]) beside the chosen one's rows. Some rows open a page
/// in place of the rows (Gestures, Page turners and shortcuts, Language,
/// Stylus, a preset). Every setting is saved ([PrefsStore]) and applies at
/// once; the general ones live in [GeneralSettings]. Search opens it at one
/// setting ([open]): its category, and its page if it has one. On a phone it
/// fills the screen.
class AppSettingsCard extends StatefulWidget {
  const AppSettingsCard({
    required this.onClose,
    this.open,
    this.onGestures,
    super.key,
  });

  final VoidCallback onClose;

  /// Support › Touch gestures: closes Settings and shows the gesture guide.
  final VoidCallback? onGestures;

  /// The setting to show first; the first category when null.
  final SettingEntry? open;

  @override
  State<AppSettingsCard> createState() => _AppSettingsCardState();
}

class _AppSettingsCardState extends State<AppSettingsCard> {
  /// Open pages, deepest last (Page turners › MIDI). Titles are asked for
  /// on each build: the page may change the language, or its own name.
  final _pages = <({String Function(AppLocalizations) title, Widget body})>[];

  /// [AppSettingsCard.open]'s page has been opened.
  bool _started = false;

  /// The categories and pages keep their place as a window is resized to a
  /// phone's size and back.
  final _viewKey = GlobalKey();

  /// Reset asks first.
  bool _confirmReset = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Once: this runs again when the language changes.
    if (_started) return;
    _started = true;
    // Opened at a setting with a page: start on that page.
    final open = widget.open;
    if (open != null && open.kind == SettingKind.page) {
      _pages.add((title: open.label, body: _pageFor(open)));
    }
  }

  /// [e]'s row: a switch, a value that opens its menu, or a chevron to its page.
  /// Using it puts it first among the search popover's recents.
  Widget _entry(SettingEntry e) {
    final l10n = context.l10n;
    void used() => RecentSearches.shared.used(RecentPick.setting(e));
    return switch (e.kind) {
      SettingKind.toggle => SettingsRow(
        icon: e.icon,
        label: e.label(l10n),
        toggle: e.on,
        onToggle: () => setState(() {
          e.flip();
          used();
        }),
      ),
      SettingKind.choice => SettingsRow(
        icon: e.icon,
        label: e.label(l10n),
        value: e.value(context),
        choices: e.choices(l10n, then: () => setState(used)),
      ),
      SettingKind.page || SettingKind.category => SettingsRow(
        icon: e.icon,
        label: e.label(l10n),
        value: e.value(context),
        opens: true,
        onTap: () {
          used();
          _push(e.label, _pageFor(e));
        },
      ),
    };
  }

  /// The page [e] opens.
  Widget _pageFor(SettingEntry e) => switch (e) {
    SettingEntry.language => const LanguagePage(),
    SettingEntry.search => const SearchSettingsPage(),
    SettingEntry.devices || SettingEntry.pageTurners => PageTurnersPage(
      onMidi: () => _push((_) => 'MIDI', const MidiPage()),
    ),
    SettingEntry.midi => const MidiPage(),
    SettingEntry.appIcon => const AppIconPage(),
    SettingEntry.gestures => const GesturesPage(),
    SettingEntry.theme => const ThemePage(),
    SettingEntry.displayModes => DisplayModesPage(
      onOpen: (m) => _push(
        (l10n) => (DisplayModes.byUid(m.uid) ?? m).title(l10n),
        DisplayModePage(mode: m, onDeleted: _closePage),
      ),
    ),
    SettingEntry.stylus => const StylusPage(),
    _ => const SizedBox.shrink(),
  };

  /// A preset's row, or a plain row that opens [page].
  Widget _row(
    IconData icon,
    String Function(AppLocalizations) label, {
    String? value,
    Widget? page,
  }) => SettingsRow(
    icon: icon,
    label: label(context.l10n),
    value: value,
    opens: true,
    onTap: page == null ? null : () => _push(label, page),
  );

  void _set(VoidCallback change) => setState(change);

  void _closePage() => setState(() => _pages.removeLast());

  /// Opens [page] on top of the open one (a page's own rows).
  void _push(String Function(AppLocalizations) title, Widget page) =>
      setState(() => _pages.add((title: title, body: page)));

  void _reset() {
    resetSettings();
    setState(() => _confirmReset = false);
  }

  void _close() {
    PrefsStore.save();
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        Restrictions.shared,
        appLanguage,
        Profiles.shared,
        GeneralSettings.shared,
        DisplayModes.changed,
      ]),
      builder: (context, _) {
        final view = SettingsSplitView(
          key: _viewKey,
          sections: _sections(),
          initialSection: widget.open?.category.index,
          page: switch (_pages.lastOrNull) {
            final p? => (title: p.title(context.l10n), body: p.body),
            null => null,
          },
          backLabel: _pages.length > 1
              ? _pages[_pages.length - 2].title(context.l10n)
              : null,
          onClosePage: _closePage,
          onSection: () => setState(_pages.clear),
          onClose: _close,
        );
        if (PhoneScreen.either(context)) return view;
        return ReaderDialog(
          eyebrow: 'ENCORE SHEETS',
          title: context.l10n.settingsTitle,
          width: 680,
          onClose: _close,
          children: [view, const SizedBox(height: 4)],
        );
      },
    );
  }
}
