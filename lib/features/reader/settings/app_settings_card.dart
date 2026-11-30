import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../backup/widgets/inline_confirm.dart';
import '../reader_models.dart';
import '../widgets/reader_dialogs.dart';
import 'app_prefs.dart';
import 'general_settings.dart';
import 'pages/advanced_page.dart';
import 'pages/ai_connections_page.dart';
import 'pages/annotation_tools_page.dart';
import 'pages/face_gestures_page.dart';
import 'pages/general_pages.dart';
import 'pages/gestures_page.dart';
import 'pages/language_page.dart';
import 'pages/midi_page.dart';
import 'pages/page_turners_page.dart';
import 'pages/profile_page.dart';
import 'pages/restrictions_page.dart';
import 'pages/stylus_page.dart';
import 'prefs_store.dart';
import 'settings_rows.dart';
import 'settings_split_view.dart';

part 'app_settings_sections.dart';

/// App settings (Settings in the Tools menu): a sidebar of categories
/// (General, Page turning, Display, Annotation, Setting presets, More)
/// beside the chosen one's rows. Some rows open a page in place of the rows
/// (Gestures, Page turners and shortcuts, Face gestures, Language, Stylus, a
/// preset,
/// Restrictions). Mostly UI only: switches and pickers change on screen,
/// but nothing is saved. Gestures, key bindings and the Display section's
/// control switches apply to the reader ([ReaderPrefs.shared]).
class AppSettingsCard extends StatefulWidget {
  const AppSettingsCard({
    required this.onClose,
    required this.onShowGuide,
    super.key,
  });

  final VoidCallback onClose;
  final VoidCallback onShowGuide;

  @override
  State<AppSettingsCard> createState() => _AppSettingsCardState();
}

class _AppSettingsCardState extends State<AppSettingsCard> {
  final _g = GeneralSettings.shared;

  /// Open pages, deepest last (Advanced options › AI connections).
  final _pages = <SettingsPage>[];

  /// Reset asks first.
  bool _confirmReset = false;

  Widget _toggle(
    IconData icon,
    String label,
    bool Function(GeneralSettings g) get,
    void Function(GeneralSettings g, bool on) set,
  ) => SettingsRow(
    icon: icon,
    label: label,
    toggle: get(_g),
    onToggle: () => _g.update(() => set(_g, !get(_g))),
  );

  /// A switch for one of the reader's own preferences.
  Widget _pref(
    IconData icon,
    String label,
    bool Function(ReaderPrefs p) get,
    void Function(ReaderPrefs p, bool on) set,
  ) {
    final p = ReaderPrefs.shared;
    return SettingsRow(
      icon: icon,
      label: label,
      toggle: get(p),
      onToggle: () => setState(() {
        set(p, !get(p));
        PrefsStore.save();
      }),
    );
  }

  /// A row that steps through [values] on each tap.
  Widget _choice<T extends Enum>(
    IconData icon,
    String label,
    List<T> values,
    T current,
    String Function(T) name,
    void Function(T) set,
  ) => SettingsRow(
    icon: icon,
    label: label,
    value: name(current),
    onCycle: () =>
        _g.update(() => set(values[(current.index + 1) % values.length])),
  );

  Widget _row(
    IconData icon,
    String label, {
    String? value,
    VoidCallback? onTap,
    Widget? page,
  }) => SettingsRow(
    icon: icon,
    label: label,
    value: value,
    opens: true,
    onTap: page == null
        ? onTap
        : () => setState(() => _pages.add((title: label, body: page))),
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
        FaceTurns.shared,
        appLanguage,
        Profiles.shared,
        GeneralSettings.shared,
      ]),
      builder: (context, _) => ReaderDialog(
        eyebrow: 'ENCORE SHEETS',
        title: 'Settings',
        width: 680,
        onClose: () {
          PrefsStore.save();
          widget.onClose();
        },
        children: [
          SettingsSplitView(
            sections: _sections(),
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
