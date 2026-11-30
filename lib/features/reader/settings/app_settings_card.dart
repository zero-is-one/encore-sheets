import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../reader_models.dart';
import '../widgets/reader_dialogs.dart';
import 'app_prefs.dart';
import 'pages/advanced_page.dart';
import 'pages/ai_connections_page.dart';
import 'pages/face_gestures_page.dart';
import 'pages/gestures_page.dart';
import 'pages/language_page.dart';
import 'pages/page_turners_page.dart';
import 'pages/profile_page.dart';
import 'pages/restrictions_page.dart';
import 'pages/stylus_page.dart';
import 'settings_rows.dart';
import 'settings_split_view.dart';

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
  final _on = <String>{'Up next', 'Show status bar'};

  /// Open pages, deepest last (Advanced options › AI connections).
  final _pages = <SettingsPage>[];

  /// Picker rows: their options, and the chosen one's index.
  static const _choices = {
    'Page transitions': ['Off', 'Slide', 'Fade', 'Curl'],
    'Flip between scores': ['Setlists', 'Library', 'Off'],
    'Page advance': ['Visible pages', 'Single page', 'Half page'],
    'Variable width': ['Low', 'Medium', 'High', 'Off'],
  };
  final _chosen = <String, int>{};

  Widget _toggle(IconData icon, String label) => SettingsRow(
    icon: icon,
    label: label,
    toggle: _on.contains(label),
    onToggle: () => setState(
      () => _on.contains(label) ? _on.remove(label) : _on.add(label),
    ),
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
      onToggle: () => setState(() => set(p, !get(p))),
    );
  }

  Widget _choice(IconData icon, String label) {
    final options = _choices[label]!;
    final i = _chosen[label] ?? 0;
    return SettingsRow(
      icon: icon,
      label: label,
      value: options[i],
      onCycle: () => setState(() => _chosen[label] = (i + 1) % options.length),
    );
  }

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

  void _closePage() => setState(() => _pages.removeLast());

  /// Opens [page] on top of the open one (a page's own rows).
  void _push(String title, Widget page) =>
      setState(() => _pages.add((title: title, body: page)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        Restrictions.shared,
        FaceTurns.shared,
        appLanguage,
        Profiles.shared,
      ]),
      builder: (context, _) => ReaderDialog(
        eyebrow: 'ENCORE SHEETS',
        title: 'Settings',
        width: 680,
        onClose: widget.onClose,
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

  List<SettingsSection> _sections() {
    const turners = PageTurnersPage();
    return [
      SettingsSection(
        icon: TablerIcons.adjustments,
        title: 'General',
        rows: [
          _toggle(TablerIcons.lock, 'Auto-lock'),
          _row(
            TablerIcons.language,
            'Language',
            value: languageLabel(appLanguage.value),
            page: const LanguagePage(),
          ),
          _row(TablerIcons.search, 'Search'),
          _row(TablerIcons.devices, 'Devices', page: turners),
          _row(TablerIcons.plug_connected, 'MIDI'),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.arrows_left_right,
        title: 'Page turning',
        rows: [
          _toggle(TablerIcons.binoculars, 'Up next'),
          _row(
            TablerIcons.hand_finger,
            'Gestures',
            page: GesturesPage(onShowGuide: widget.onShowGuide),
          ),
          _row(
            TablerIcons.command,
            'Page turners and shortcuts',
            page: turners,
          ),
          _row(
            TablerIcons.face_id,
            'Face gestures',
            value: FaceTurns.shared.on ? 'On' : 'Off',
            page: const FaceGesturesPage(),
          ),
          _choice(TablerIcons.files, 'Page transitions'),
          _choice(TablerIcons.list_details, 'Flip between scores'),
          _choice(TablerIcons.columns_2, 'Page advance'),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.palette,
        title: 'Display',
        rows: [
          _toggle(TablerIcons.app_window, 'Show status bar'),
          _pref(
            TablerIcons.dots,
            'Always show seek bar',
            (p) => p.alwaysShowSeek,
            (p, on) => p.alwaysShowSeek = on,
          ),
          _pref(
            TablerIcons.eye_off,
            'Auto-hide controls on open',
            (p) => p.autoHide,
            (p, on) => p.autoHide = on,
          ),
          _pref(
            TablerIcons.hash,
            'Show page number on turn',
            (p) => p.pagePill,
            (p, on) => p.pagePill = on,
          ),
          _row(TablerIcons.palette, 'Theme'),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.brush,
        title: 'Annotation',
        rows: [
          _toggle(TablerIcons.zoom, 'Exit two-up mode'),
          _row(TablerIcons.ballpen, 'Stylus', page: const StylusPage()),
          _row(TablerIcons.tools, 'Annotation tools'),
          _choice(TablerIcons.signature, 'Variable width'),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.stack_2,
        title: 'Setting presets',
        note:
            'Save your current settings under a name, then switch back to '
            'them in one tap.',
        rows: [
          for (final p in Profiles.shared.items)
            _row(
              Profiles.shared.active == p
                  ? TablerIcons.circle_check
                  : TablerIcons.stack_2,
              p.name,
              value: Profiles.shared.active == p ? 'Active' : null,
              page: ProfilePage(profile: p, onDone: _closePage),
            ),
          _row(
            TablerIcons.plus,
            'Save current settings as…',
            page: ProfilePage(onDone: _closePage),
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.dots,
        title: 'More',
        rows: [
          _row(TablerIcons.accessible, 'Accessibility'),
          _row(TablerIcons.square, 'App icon'),
          _row(
            TablerIcons.adjustments_cog,
            'Advanced options',
            page: AdvancedPage(
              onAiConnections: () =>
                  _push('AI connections', const AiConnectionsPage()),
            ),
          ),
          _row(
            TablerIcons.shield_lock,
            'Restrictions',
            value: Restrictions.shared.any ? 'On' : 'Off',
            page: const RestrictionsPage(),
          ),
          SettingsRow(
            icon: TablerIcons.circle_x,
            label: 'Reset',
            action: 'Reset…',
            onTap: () {},
          ),
        ],
      ),
    ];
  }
}
