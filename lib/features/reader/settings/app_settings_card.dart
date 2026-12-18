import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../backup/widgets/inline_confirm.dart';
import '../../storage/widgets/storage_page.dart';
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
import 'setting_entries.dart';
import 'settings_rows.dart';
import 'settings_split_view.dart';

part 'app_settings_sections.dart';

/// App settings (Settings in the Tools menu): a sidebar of categories
/// ([SettingsCategory]) beside the chosen one's rows. Some rows open a page
/// in place of the rows (Gestures, Page turners and shortcuts, Language,
/// Stylus, a preset). Every setting is saved ([PrefsStore]) and applies at
/// once; the general ones live in [GeneralSettings]. Search opens it at one
/// setting ([open]): its category, and its page if it has one.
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
  /// Open pages, deepest last (Page turners › MIDI).
  final _pages = <SettingsPage>[];

  /// Reset asks first.
  bool _confirmReset = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Opened at a setting with a page: start on that page.
    final open = widget.open;
    if (_pages.isEmpty && open != null && open.kind == SettingKind.page) {
      _pages.add((title: open.label(context.l10n), body: _pageFor(open)));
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
          _push(e.label(l10n), _pageFor(e));
        },
      ),
    };
  }

  /// The page [e] opens.
  Widget _pageFor(SettingEntry e) => switch (e) {
    SettingEntry.language => const LanguagePage(),
    SettingEntry.search => const SearchSettingsPage(),
    SettingEntry.devices || SettingEntry.pageTurners => PageTurnersPage(
      onMidi: () => _push('MIDI', const MidiPage()),
    ),
    SettingEntry.midi => const MidiPage(),
    SettingEntry.appIcon => const AppIconPage(),
    SettingEntry.gestures => const GesturesPage(),
    SettingEntry.theme => const ThemePage(),
    SettingEntry.displayModes => DisplayModesPage(
      onOpen: (m) => _push(
        m.title(context.l10n),
        DisplayModePage(mode: m, onDeleted: _closePage),
      ),
    ),
    SettingEntry.stylus => const StylusPage(),
    _ => const SizedBox.shrink(),
  };

  /// A preset's row, or a plain row that opens [page].
  Widget _row(IconData icon, String label, {String? value, Widget? page}) =>
      SettingsRow(
        icon: icon,
        label: label,
        value: value,
        opens: true,
        onTap: page == null ? null : () => _push(label, page),
      );

  void _set(VoidCallback change) => setState(change);

  void _closePage() => setState(() => _pages.removeLast());

  /// Opens [page] on top of the open one (a page's own rows).
  void _push(String title, Widget page) =>
      setState(() => _pages.add((title: title, body: page)));

  void _reset() {
    GeneralSettings.shared.reset();
    resetReaderPrefs();
    PrefsStore.save();
    setState(() => _confirmReset = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        Restrictions.shared,
        appLanguage,
        Profiles.shared,
        GeneralSettings.shared,
      ]),
      builder: (context, _) => ReaderDialog(
        eyebrow: 'ENCORE SHEETS',
        title: context.l10n.settingsTitle,
        width: 680,
        onClose: () {
          PrefsStore.save();
          widget.onClose();
        },
        children: [
          SettingsSplitView(
            sections: _sections(),
            initialSection: widget.open?.category.index,
            page: _pages.lastOrNull,
            backLabel: _pages.length > 1
                ? _pages[_pages.length - 2].title
                : null,
            onClosePage: _closePage,
            onSection: () => setState(_pages.clear),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
